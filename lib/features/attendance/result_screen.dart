import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/time.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/ui.dart';
import '../profile/me_provider.dart';
import 'attendance.dart';
import 'home_screen.dart' show formatDistance;

/// Natija: muvaffaqiyat yoki birinchi rad etish sababi (matn backend'dan, mantiq `code` bo'yicha).
/// `pop(true)` — "Qayta urinish".
class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key, required this.result});

  final CheckResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    final ok = result.success;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop(false)),
        title: Text(
          ok ? 'Davomat qayd etildi' : 'Davomat qayd etilmadi',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            _ResultIcon(ok: ok),
            const SizedBox(height: 16),
            Text(
              ok ? (result.pendingReview ? 'Qabul qilindi' : 'Muvaffaqiyatli!') : 'Tasdiqlanmadi',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.text),
            ),
            const SizedBox(height: 6),
            Text(
              ok
                  ? result.pendingReview
                      ? 'Siz ofisdan tashqaridasiz — tekshiruvchi lokatsiyani ko\'rib tasdiqlaydi'
                      : (result.isCheckIn ? 'Kelish tizimda qayd etildi' : 'Ketish tizimda qayd etildi')
                  : 'Davomatni qayd etishda muammo chiqdi',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 16),
            ),
            const SizedBox(height: 20),
            if (ok) _SuccessDetails(result: result, name: me?.fullName, branch: me?.branch.name),
            if (!ok) _FailureDetails(result: result, radius: me?.branch.radiusM),
            const SizedBox(height: 24),
            if (!ok && result.canRetry) ...[
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.refresh),
                label: const Text('Qayta urinish'),
              ),
              const SizedBox(height: 10),
            ],
            if (ok) ...[
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.home_outlined),
                label: const Text('Bosh sahifaga'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context.go('/history'),
                icon: const Icon(Icons.history),
                label: const Text("Tarixni ko'rish"),
              ),
            ] else
              OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Bosh sahifa')),
          ],
        ),
      ),
    );
  }
}

class _ResultIcon extends StatelessWidget {
  const _ResultIcon({required this.ok});

  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.success : AppColors.danger;
    return Center(
      child: Container(
        width: 132,
        height: 132,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12)),
        child: Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? const Color(0xFF0E4D2C) : color),
            child: Icon(ok ? Icons.check : Icons.close, size: 56, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _SuccessDetails extends StatelessWidget {
  const _SuccessDetails({required this.result, required this.name, required this.branch});

  final CheckResult result;
  final String? name;
  final String? branch;

  @override
  Widget build(BuildContext context) {
    final record = result.attendance!;
    final time = result.isCheckIn ? record.checkInAt : record.checkOutAt;
    final distance = result.isCheckIn ? record.checkInDistanceM : record.checkOutDistanceM;
    final StatusBadge badge;
    if (result.pendingReview) {
      badge = const StatusBadge('Tasdiq kutilmoqda', tone: BadgeTone.warning);
    } else if (result.isCheckIn) {
      badge = record.isLate
          ? StatusBadge('${formatDuration(record.lateMinutes)} kech', tone: BadgeTone.danger)
          : const StatusBadge("O'z vaqtida");
    } else {
      badge = record.leftEarly
          ? StatusBadge('${formatDuration(record.earlyLeaveMinutes)} erta', tone: BadgeTone.warning)
          : const StatusBadge('Normal');
    }
    return Column(
      children: [
        Center(
          child: StatusBadge(
            '${formatTime(time)}${branch == null ? '' : '  •  $branch'}',
            tone: BadgeTone.info,
            icon: Icons.schedule,
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.badge_outlined, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('XODIM', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                        Text(name ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  badge,
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    _Row(icon: Icons.calendar_today_outlined, label: 'Sana va vaqt', value: _dateTime(time)),
                    if (result.pendingReview)
                      _Row(
                        icon: Icons.location_on_outlined,
                        label: 'Joylashuv',
                        value: distance == null ? 'Ofisdan tashqarida' : 'Ofisdan ${formatDistance(distance)}',
                        extra: 'Tasdiq kutilmoqda',
                        extraColor: AppColors.warning,
                      )
                    else
                      _Row(
                        icon: Icons.location_on_outlined,
                        label: 'Geozona',
                        value: branch ?? '—',
                        extra: distance == null ? null : 'Radius ichida ($distance m)',
                      ),
                    const _Row(icon: Icons.face_retouching_natural, label: 'Yuz', value: 'Tasdiqlandi'),
                    _Row(icon: Icons.tag, label: 'Yozuv ID', value: '#${record.id}'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _dateTime(DateTime? moment) {
    if (moment == null) return '—';
    final local = toTashkent(moment);
    return '${formatDayMonth(DateTime(local.year, local.month, local.day))}, ${formatTimeSeconds(moment)}';
  }
}

class _FailureDetails extends StatelessWidget {
  const _FailureDetails({required this.result, required this.radius});

  final CheckResult result;
  final int? radius;

  @override
  Widget build(BuildContext context) {
    final distance = result.details['distance_m'];
    final allowed = result.details['radius_m'] ?? radius;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.dangerBg, borderRadius: BorderRadius.circular(16)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, color: AppColors.danger),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
        if (result.code == 'out_of_range' && distance is int) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Aniqlangan tafsilotlar', style: TextStyle(fontWeight: FontWeight.w600))),
                    if (result.accuracyM != null)
                      StatusBadge('GPS ±${result.accuracyM!.round()} m', tone: BadgeTone.info),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: AppColors.danger),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('Joriy masofa', style: TextStyle(fontWeight: FontWeight.w600))),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$distance metr',
                            style: const TextStyle(color: AppColors.danger, fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                          if (allowed != null)
                            Text('Me\'yor: $allowed metr', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  "Iltimos, ofis binosiga yaqinroq boring yoki ochiqroq joyga chiqib qayta urinib ko'ring.",
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
        if (result.code == 'mock_location') ...[
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => showMessage(
              context,
              "Telefoningizda joylashuvni o'zgartiruvchi ilova (Fake GPS va h.k.) yoki dasturchi sozlamalaridagi "
              "'Mock location' yoqilgan. Uni o'chirib, qayta urinib ko'ring.",
            ),
            child: const Text('Nima qilish kerak?'),
          ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.value, this.extra, this.extraColor});

  final IconData icon;
  final String label;
  final String value;
  final String? extra;
  final Color? extraColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (extra != null)
                Text(
                  extra!,
                  style: TextStyle(color: extraColor ?? AppColors.success, fontSize: 12, fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
