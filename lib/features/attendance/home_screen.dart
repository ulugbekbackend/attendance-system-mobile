import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_error.dart';
import '../../core/device/location.dart';
import '../../core/theme.dart';
import '../../core/time.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/ui.dart';
import '../camera/camera_screen.dart';
import '../camera/liveness.dart';
import '../profile/me.dart';
import '../profile/me_provider.dart';
import 'attendance.dart';
import 'attendance_repository.dart';
import 'server_clock.dart';

/// Bosh sahifa: salomlashish, jonli (server) vaqt, Keldim / Ketdim, bugungi holat.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ilova fondan qaytganda: profil (filial, smena) va bugungi holat qayta olinadi.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) {
      ref
        ..invalidate(meProvider)
        ..invalidate(todayProvider);
    }
  }

  /// Pastga tortib yangilash: profil ham (filial nomi, smena admin'da o'zgargan bo'lishi mumkin).
  Future<void> _refresh() => Future.wait([ref.refresh(meProvider.future), ref.refresh(todayProvider.future)]);

  /// Keldim / Ketdim: harakat → kamera → (joylashuv + yuborish) → natija.
  Future<void> _check(CheckKind kind) async {
    if (_busy) return;
    // Birinchi kelish / oxirgi ketish: ketish qayta bosilsa — oxirgisi yoziladi, lekin avval tasdiqlanadi.
    final checkedOutAt = ref.read(todayProvider).value?.attendance?.checkOutAt;
    if (kind == CheckKind.checkOut && checkedOutAt != null && !await _confirmCheckOutUpdate(checkedOutAt)) return;
    if (!mounted || !await ensureCamera(context) || !mounted) return;
    final repository = ref.read(attendanceRepositoryProvider);

    // 0. Undiruvchi: joylashuv kameradan oldin — ofisdan tashqarida bo'lsa shartnoma raqami so'raladi
    //    (nonce 60 s yashaydi, shuning uchun bu bosqich undan oldin).
    LocationData? location;
    var contractNumber = '';
    final me = ref.read(meProvider).value;
    if (me != null && me.isCollector) {
      setState(() => _busy = true);
      try {
        location = await obtainLocation(context);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      if (location == null || !mounted) return;
      final distance = Geolocator.distanceBetween(location.lat, location.lng, me.branch.lat, me.branch.lng);
      if (distance > me.branch.radiusM) {
        final value = await askContractNumber(context, distance.round());
        if (value == null || !mounted) return;
        contractNumber = value;
      }
    }

    // 1. Server tasodifiy harakat tanlaydi (nonce bilan bog'langan).
    final ({String nonce, String action}) challenge;
    try {
      challenge = await repository.challenge();
    } on ApiError catch (e) {
      if (mounted) await showMessage(context, e.message);
      return;
    }
    if (!mounted) return;

    // 2. Kamera: harakat bajariladi, rasm avtomatik olinadi.
    final photo = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(
        builder: (_) => CameraScreen(
          title: kind == CheckKind.checkIn ? 'Kelishni tasdiqlash' : 'Ketishni tasdiqlash',
          challenge: livenessActionFromApi(challenge.action),
        ),
      ),
    );
    if (photo == null || !mounted) return;

    // 3. Joylashuv va yuborish.
    setState(() => _busy = true);
    try {
      location ??= await obtainLocation(context);
      if (location == null) return;
      final result = await repository.check(
        kind,
        photo,
        location,
        nonce: challenge.nonce,
        action: challenge.action,
        contractNumber: contractNumber,
      );
      ref
        ..invalidate(todayProvider)
        ..invalidate(statsProvider);
      if (!mounted) return;
      final retry = await context.push<bool>('/result', extra: result);
      if (retry == true && mounted) unawaited(_check(kind));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmCheckOutUpdate(DateTime checkedOutAt) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ketish qayd etilgan'),
        content: Text(
          'Siz bugun ${formatTime(checkedOutAt)} da ketish qayd etgansiz. '
          'Ketish vaqtini hozirgi vaqtga yangilaysizmi?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Yo'q")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ha, yangilash')),
        ],
      ),
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    final today = ref.watch(todayProvider);
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: _refresh,
          child: today.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(ApiError.from(e).message, textAlign: TextAlign.center),
                TextButton(onPressed: () => ref.invalidate(todayProvider), child: const Text('Qayta urinish')),
              ],
            ),
            data: (data) => _HomeContent(today: data, me: me, onCheck: _busy ? null : _check),
          ),
        ),
        if (_busy)
          const ColoredBox(
            color: Colors.black38,
            child: Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [CircularProgressIndicator(), SizedBox(height: 16), Text('Tekshirilmoqda...')],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.today, required this.me, required this.onCheck});

  final Today today;
  final Me? me;
  final void Function(CheckKind)? onCheck;

  @override
  Widget build(BuildContext context) {
    final record = today.attendance;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _GreetingCard(today: today, me: me),
        const SizedBox(height: 16),
        _ClockCard(today: today, onCheck: onCheck),
        const SizedBox(height: 20),
        Row(
          children: [
            const Text('Bugungi holat', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const Spacer(),
            if (today.isWorkDay)
              Text(
                'Standart reja: ${shiftHours(today.shiftStart, today.shiftEnd)}',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _TimeCard(
                title: 'Kelish vaqti',
                icon: Icons.login,
                time: record?.checkInAt,
                planned: today.shiftStart,
                badge: record?.checkInAt == null
                    ? null
                    : reviewBadge(record!.checkInReview) ??
                        (record.isLate
                            ? StatusBadge('${formatDuration(record.lateMinutes)} kech', tone: BadgeTone.danger)
                            : const StatusBadge("O'z vaqtida")),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TimeCard(
                title: 'Ketish vaqti',
                icon: Icons.logout,
                time: record?.checkOutAt,
                planned: today.shiftEnd,
                badge: record?.checkOutAt == null
                    ? (record?.checkInAt != null ? const StatusBadge('Kutilmoqda', tone: BadgeTone.neutral) : null)
                    : reviewBadge(record!.checkOutReview) ??
                        (record.leftEarly
                            ? StatusBadge('${formatDuration(record.earlyLeaveMinutes)} erta', tone: BadgeTone.warning)
                            : const StatusBadge('Normal')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const InfoNote(
          title: 'Muhim eslatma',
          body: "Davomatni qayd etish uchun ofis hududida (geolokatsiya) bo'lishingiz va yuzingiz tasdiqlanishi shart.",
        ),
      ],
    );
  }
}

class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.today, required this.me});

  final Today today;
  final Me? me;

  @override
  Widget build(BuildContext context) {
    final name = me?.firstName.isNotEmpty == true ? me!.firstName : 'xodim';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Assalomu alaykum, $name',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Text('Bugun: ${formatServerDate(today.serverTime)}', style: const TextStyle(color: AppColors.textMuted)),
                ],
              ),
              if (today.isWorkDay)
                StatusBadge(
                  '${formatTime(today.shiftStart)} - ${formatTime(today.shiftEnd)}',
                  tone: BadgeTone.info,
                  icon: Icons.schedule,
                ),
            ],
          ),
          if (me != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.apartment_outlined, size: 16, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Expanded(child: Text(me!.branch.name, style: const TextStyle(color: AppColors.textMuted))),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ClockCard extends StatelessWidget {
  const _ClockCard({required this.today, required this.onCheck});

  final Today today;
  final void Function(CheckKind)? onCheck;

  String get _status {
    final record = today.attendance;
    if (!today.isWorkDay) return 'Bugun dam olish kuni';
    if (record?.checkInAt == null) return 'Kelganingizni tasdiqlang va ish kunini boshlang';
    if (record?.checkOutAt == null) return 'Ish kuni davom etmoqda';
    return 'Ish kuni yakunlandi';
  }

  @override
  Widget build(BuildContext context) {
    final checkedOut = today.attendance?.checkOutAt != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE6F0FC), Color(0xFFD3E5FA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          children: [
            const StatusBadge('JONLI VAQT', tone: BadgeTone.neutral),
            const SizedBox(height: 8),
            ServerClock(
              serverTime: today.serverTime,
              showSeconds: true,
              showDate: false,
              style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
            ),
            const SizedBox(height: 4),
            Text(
              _status,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text),
            ),
            const SizedBox(height: 16),
            if (today.canCheckIn) ...[
              FilledButton.icon(
                onPressed: onCheck == null ? null : () => onCheck!(CheckKind.checkIn),
                icon: const Icon(Icons.face_retouching_natural),
                label: const Text('Yuz orqali tasdiqlash'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
              ),
              const SizedBox(height: 10),
              const OutlinedButton(onPressed: null, child: Text('Ketishni qayd etish')),
            ] else if (today.canCheckOut)
              FilledButton.icon(
                onPressed: onCheck == null ? null : () => onCheck!(CheckKind.checkOut),
                icon: const Icon(Icons.logout),
                label: Text(checkedOut ? 'Ketish vaqtini yangilash' : 'Ketishni qayd etish'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.title, required this.icon, required this.time, required this.planned, this.badge});

  final String title;
  final IconData icon;
  final DateTime? time;
  final DateTime? planned;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textMuted))),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            time == null ? '--:--' : formatTime(time),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: time == null ? AppColors.textMuted : AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
          Text('Rejali: ${formatTime(planned)}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          if (badge != null) ...[const SizedBox(height: 6), badge!],
        ],
      ),
    );
  }
}

/// Ofisdan tashqari qayd holati (undiruvchi); ofisda qayd etilgan bo'lsa — null.
StatusBadge? reviewBadge(String review) => switch (review) {
      'pending' => const StatusBadge('Tasdiq kutilmoqda', tone: BadgeTone.warning),
      'approved' => const StatusBadge('Tasdiqlandi'),
      'rejected' => const StatusBadge('Rad etildi', tone: BadgeTone.danger),
      _ => null,
    };

/// Undiruvchi ofisdan tashqarida: shartnoma raqami (to'liq, harflari bilan). Bekor qilinsa — null.
Future<String?> askContractNumber(BuildContext context, int distanceM) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final value = controller.text.trim();
        return AlertDialog(
          title: const Text('Ofisdan tashqaridasiz'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Siz ofisdan ${formatDistance(distanceM)} uzoqdasiz. Undiruv joyida bo\'lsangiz, shartnoma raqamini '
                'kiriting — qayd tekshiruvchiga tasdiqlash uchun yuboriladi.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: 50,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Shartnoma raqami', hintText: 'Masalan: HN12345'),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Bekor qilish')),
            FilledButton(
              onPressed: value.isEmpty ? null : () => Navigator.pop(context, value),
              child: const Text('Davom etish'),
            ),
          ],
        );
      },
    ),
  ).whenComplete(controller.dispose);
}

String formatDistance(int meters) => meters >= 1000 ? '${(meters / 1000).toStringAsFixed(1)} km' : '$meters m';
