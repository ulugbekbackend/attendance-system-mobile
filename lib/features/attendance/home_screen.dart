import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_error.dart';
import '../../core/time.dart';
import '../../core/widgets/dialogs.dart';
import '../auth/session.dart';
import '../camera/camera_screen.dart';
import '../camera/liveness.dart';
import '../profile/me_provider.dart';
import 'attendance.dart';
import 'attendance_repository.dart';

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

  /// Keldim / Ketdim: kamera → (joylashuv + nonce + yuborish) → natija.
  Future<void> _check(CheckKind kind) async {
    if (_busy) return;
    // Birinchi kelish / oxirgi ketish: ketish qayta bosilsa — oxirgisi yoziladi, lekin avval tasdiqlanadi.
    final checkedOutAt = ref.read(todayProvider).value?.attendance?.checkOutAt;
    if (kind == CheckKind.checkOut && checkedOutAt != null && !await _confirmCheckOutUpdate(checkedOutAt)) return;
    if (!mounted || !await ensureCamera(context) || !mounted) return;
    final repository = ref.read(attendanceRepositoryProvider);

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
          title: kind == CheckKind.checkIn ? 'Keldim' : 'Ketdim',
          challenge: livenessActionFromApi(challenge.action),
        ),
      ),
    );
    if (photo == null || !mounted) return;

    // 3. Joylashuv va yuborish.
    setState(() => _busy = true);
    try {
      final location = await obtainLocation(context);
      if (location == null) return;
      final result = await repository.check(kind, photo, location, nonce: challenge.nonce, action: challenge.action);
      ref.invalidate(todayProvider);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(me?.fullName ?? 'Attendance'),
        actions: [
          IconButton(tooltip: 'Tarix', icon: const Icon(Icons.history), onPressed: () => context.push('/history')),
          IconButton(
            tooltip: 'Chiqish',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      body: Stack(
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
              data: (data) => _TodayView(today: data, branch: me?.branch.name, onCheck: _busy ? null : _check),
            ),
          ),
          if (_busy)
            const ColoredBox(
              color: Colors.black38,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text('Tekshirilmoqda...'),
                    ]),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TodayView extends StatelessWidget {
  const _TodayView({required this.today, required this.branch, required this.onCheck});

  final Today today;
  final String? branch;
  final void Function(CheckKind)? onCheck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final record = today.attendance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ServerClock(serverTime: today.serverTime),
        if (branch != null) Text(branch!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Text(
          today.isWorkDay
              ? 'Ish vaqti: ${formatTime(today.shiftStart)} – ${formatTime(today.shiftEnd)}'
              : 'Bugun dam olish kuni',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Row(
                  label: 'Keldi',
                  value: formatTime(record?.checkInAt),
                  note: record == null ? null : (record.isLate ? '${formatDuration(record.lateMinutes)} kechikdi' : "o'z vaqtida"),
                  warn: record?.isLate ?? false,
                ),
                const Divider(),
                _Row(
                  label: 'Ketdi',
                  value: formatTime(record?.checkOutAt),
                  note: record?.checkOutAt == null
                      ? null
                      : (record!.leftEarly ? '${formatDuration(record.earlyLeaveMinutes)} erta' : null),
                  warn: record?.leftEarly ?? false,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        _BigButton(
          label: 'Keldim',
          icon: Icons.login,
          onPressed: today.canCheckIn && onCheck != null ? () => onCheck!(CheckKind.checkIn) : null,
        ),
        const SizedBox(height: 16),
        _BigButton(
          label: record?.checkOutAt == null ? 'Ketdim' : 'Ketdim (yangilash)',
          icon: Icons.logout,
          onPressed: today.canCheckOut && onCheck != null ? () => onCheck!(CheckKind.checkOut) : null,
        ),
      ],
    );
  }
}

/// Server vaqti + qurilmaning monoton taymeri (telefon soati o'zgartirilsa ham ta'sir qilmaydi).
class _ServerClock extends StatefulWidget {
  const _ServerClock({required this.serverTime});

  final DateTime serverTime;

  @override
  State<_ServerClock> createState() => _ServerClockState();
}

class _ServerClockState extends State<_ServerClock> {
  final _elapsed = Stopwatch()..start();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.serverTime.add(_elapsed.elapsed);
    final local = toTashkent(now);
    return Column(
      children: [
        Text(formatTime(now), style: Theme.of(context).textTheme.displayMedium),
        Text(formatDate(DateTime(local.year, local.month, local.day)), style: Theme.of(context).textTheme.titleSmall),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.note, this.warn = false});

  final String label;
  final String value;
  final String? note;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.titleMedium)),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text(note!, style: TextStyle(color: warn ? theme.colorScheme.error : Colors.green.shade700)),
          ),
        Text(value, style: theme.textTheme.titleLarge),
      ],
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.icon, required this.onPressed});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 28),
      label: Text(label, style: const TextStyle(fontSize: 22)),
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72)),
    );
  }
}
