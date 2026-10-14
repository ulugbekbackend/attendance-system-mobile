import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/widgets/dialogs.dart';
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
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  "Yuzingiz hali ro'yxatdan o'tmagan.\nMenejeringizdan ruxsat oching deb so'rang, keyin ilovani qayta oching.",
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  "Ofisda turib, yorug' joyda 3 ta rasm oling. Ko'zoynak va niqobsiz, yuz to'liq ko'rinsin.",
                ),
                const SizedBox(height: 16),
                for (final (i, step) in _steps.indexed)
                  Card(
                    child: ListTile(
                      leading: _photos[i] == null
                          ? CircleAvatar(child: Text('${i + 1}'))
                          : CircleAvatar(backgroundImage: MemoryImage(_photos[i]!)),
                      title: Text(step),
                      trailing: Icon(_photos[i] == null ? Icons.camera_alt : Icons.check_circle,
                          color: _photos[i] == null ? null : Colors.green),
                      onTap: _busy ? null : () => _take(i),
                    ),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: ready && !_busy ? _submit : null,
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  child: _busy ? const CircularProgressIndicator() : const Text('Yuborish'),
                ),
              ],
            ),
    );
  }
}
