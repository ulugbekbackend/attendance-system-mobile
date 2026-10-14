import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/api/api_error.dart';
import '../../core/theme.dart';
import '../../core/widgets/ui.dart';
import '../attendance/attendance_repository.dart';
import '../auth/session.dart';
import '../profile/me_provider.dart';

final _consentTextProvider = FutureProvider.autoDispose((ref) => ref.read(attendanceRepositoryProvider).consentText());

/// Ruxsatlar (kamera, joylashuv) va biometrik ma'lumotga rozilik — bitta ekranda.
/// Rozilik matni va versiyasi serverdan keladi (admin o'zgartiradi).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> with WidgetsBindingObserver {
  bool _camera = false;
  bool _location = false;
  bool _agreed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sozlamalardan qaytganda holat yangilansin.
    if (state == AppLifecycleState.resumed) _refreshPermissions();
  }

  Future<void> _refreshPermissions() async {
    final camera = await Permission.camera.isGranted;
    final location = await Geolocator.checkPermission();
    if (!mounted) return;
    setState(() {
      _camera = camera;
      _location = location == LocationPermission.always || location == LocationPermission.whileInUse;
    });
  }

  Future<void> _requestCamera() async {
    final status = await Permission.camera.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    await _refreshPermissions();
  }

  Future<void> _requestLocation() async {
    final permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.deniedForever) await Geolocator.openAppSettings();
    await _refreshPermissions();
  }

  Future<void> _continue(int version) async {
    setState(() => _busy = true);
    try {
      if (!_camera) await _requestCamera();
      if (!_location) await _requestLocation();
      await ref.read(attendanceRepositoryProvider).giveConsent(version);
      ref.invalidate(meProvider);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      ref.invalidate(_consentTextProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showPolicy(String text) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const Text('Biometrik ma\'lumotga rozilik', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Text(text, style: const TextStyle(height: 1.45)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final consent = ref.watch(_consentTextProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        actions: [
          IconButton(
            tooltip: 'Chiqish',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      body: consent.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ApiError.from(e).message, textAlign: TextAlign.center),
              TextButton(onPressed: () => ref.invalidate(_consentTextProvider), child: const Text('Qayta urinish')),
            ],
          ),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              'RUXSATLAR VA XAVFSIZLIK',
              style: theme.textTheme.labelMedium?.copyWith(color: AppColors.primary, letterSpacing: 0.5),
            ),
            const SizedBox(height: 6),
            Text(
              'Tizimdan foydalanish uchun ruxsatlar',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              "Davomatni to'g'ri qayd etish uchun quyidagi ruxsatlarni tasdiqlang",
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 20),
            _PermissionCard(
              icon: Icons.photo_camera_outlined,
              title: 'Kamera',
              subtitle: 'Yuz orqali tasdiqlab, davomatni qayd qilish uchun',
              granted: _camera,
              onTap: _requestCamera,
            ),
            const SizedBox(height: 12),
            _PermissionCard(
              icon: Icons.location_on_outlined,
              title: 'Joylashuv (Geolokatsiya)',
              subtitle: 'Ishxona hududida ekaningizni tekshirish uchun',
              granted: _location,
              onTap: _requestLocation,
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _CardHeader(
                    icon: Icons.fingerprint,
                    title: "Biometrik ma'lumotga rozilik",
                    subtitle: "Yuz ma'lumotlaringizni davomat uchun qayta ishlashga rozilik",
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Checkbox(value: _agreed, onChanged: (v) => setState(() => _agreed = v ?? false)),
                      const Text('Roziman', style: TextStyle(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      if (_agreed) const StatusBadge('Tasdiqlandi', icon: Icons.verified_user_outlined),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: () => _showPolicy(data.text),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text("Rozilik matnini to'liq o'qish"),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const InfoNote(
              icon: Icons.lock_outline,
              title: "Ma'lumotlaringiz qanday ishlatiladi",
              body: "Faqat davomatni hisoblash va xavfsizlik uchun. O'zbekistondagi serverda saqlanadi, "
                  "selfilar 30 kundan keyin o'chiriladi. Rozilikni istalgan vaqtda qaytarib olishingiz mumkin.",
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _agreed && !_busy ? () => _continue(data.version) : null,
              child: _busy
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [Text('Davom etish'), SizedBox(width: 8), Icon(Icons.arrow_forward, size: 20)],
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              _camera && _location && _agreed ? 'Barcha shartlar bajarilgan' : 'Rozilik belgilanishi shart',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: AppColors.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: granted ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CardHeader(icon: icon, title: title, subtitle: subtitle),
            const SizedBox(height: 12),
            Row(
              children: [
                granted
                    ? const StatusBadge('Ruxsat berildi')
                    : const StatusBadge('Ruxsat berish uchun bosing', tone: BadgeTone.warning),
                const Spacer(),
                Icon(
                  granted ? Icons.check_circle : Icons.chevron_right,
                  color: granted ? AppColors.success : AppColors.textMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
