import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/ui.dart';
import '../attendance/attendance_repository.dart';
import '../auth/session.dart';
import '../camera/camera_screen.dart';
import '../profile/me_provider.dart';

const _steps = [
  "To'g'ri kameraga qarang",
  "Boshingizni biroz chapga buring",
  "Boshingizni biroz o'ngga buring",
];

/// Yuzni ro'yxatdan o'tkazish: 3 ta rasm + joylashuv (faqat ofis hududida qabul qilinadi).
class EnrollScreen extends ConsumerStatefulWidget {
  const EnrollScreen({super.key});

  @override
  ConsumerState<EnrollScreen> createState() => _EnrollScreenState();
}

class _EnrollScreenState extends ConsumerState<EnrollScreen> {
  final List<Uint8List?> _photos = List.filled(_steps.length, null);
  bool _busy = false;

  Future<void> _take(int index) async {
    if (!await ensureCamera(context) || !mounted) return;
    final photo = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute(builder: (_) => CameraScreen(title: 'Rasm ${index + 1}/${_steps.length}', hint: _steps[index])),
    );
    if (photo != null) setState(() => _photos[index] = photo);
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final location = await obtainLocation(context);
      if (location == null) return;
      await ref.read(attendanceRepositoryProvider).enroll(_photos.cast<Uint8List>(), location);
      ref.invalidate(meProvider);
    } on ApiError catch (e) {
      if (mounted) await showMessage(context, e.message, title: "Ro'yxatdan o'tmadi");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).value;
    final canEnroll = me?.canEnroll ?? false;
    final ready = _photos.every((p) => p != null);
    return Scaffold(
      appBar: AppBar(
        title: const Text("Yuzni ro'yxatdan o'tkazish"),
        actions: [
          IconButton(
            tooltip: 'Chiqish',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).logout(),
          ),
        ],
      ),
      body: !canEnroll
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: InfoNote(
                  icon: Icons.lock_clock_outlined,
                  title: "Yuzingiz hali ro'yxatdan o'tmagan",
                  body: "Menejeringizdan yuz ro'yxatini ochishni so'rang, keyin ilovani qayta oching.",
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                LinearProgressIndicator(
                  value: _photos.where((p) => p != null).length / _steps.length,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                  backgroundColor: AppColors.infoBg,
                ),
                const SizedBox(height: 16),
                const InfoNote(
                  icon: Icons.lightbulb_outline,
                  title: 'Ofisda, yorug\' joyda turing',
                  body: "3 ta rasm oling. Ko'zoynak va niqobsiz, yuz to'liq ko'rinsin. Ro'yxatdan o'tish faqat ofis hududida.",
                ),
                const SizedBox(height: 16),
                for (final (i, step) in _steps.indexed) ...[
                  InkWell(
                    onTap: _busy ? null : () => _take(i),
                    borderRadius: BorderRadius.circular(16),
                    child: AppCard(
                      child: Row(
                        children: [
                          _photos[i] == null
                              ? CircleAvatar(
                                  backgroundColor: AppColors.infoBg,
                                  child: Text('${i + 1}', style: const TextStyle(color: AppColors.primary)),
                                )
                              : CircleAvatar(backgroundImage: MemoryImage(_photos[i]!)),
                          const SizedBox(width: 14),
                          Expanded(child: Text(step, style: const TextStyle(fontWeight: FontWeight.w600))),
                          _photos[i] == null
                              ? const Icon(Icons.photo_camera_outlined, color: AppColors.primary)
                              : const StatusBadge('Tayyor'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: ready && !_busy ? _submit : null,
                  child: _busy
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Yuborish'),
                ),
              ],
            ),
    );
  }
}
