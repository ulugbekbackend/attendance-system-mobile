import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../../core/widgets/ui.dart';
import '../profile/me_provider.dart';
import 'session.dart';

/// Sessiya va profil yuklanayotganda; xatoda — sabab va "Qayta urinish".
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final error = me.hasError ? ApiError.from(me.error!) : null;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: error == null || error.code == 'not_authenticated'
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppLogo(size: 72),
                    SizedBox(height: 16),
                    Text('Attendance', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    SizedBox(height: 24),
                    CircularProgressIndicator(),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 56),
                    const SizedBox(height: 12),
                    Text(error.message, textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    if (error.code != 'not_employee')
                      FilledButton(onPressed: () => ref.invalidate(meProvider), child: const Text('Qayta urinish')),
                    TextButton(
                      onPressed: () => ref.read(sessionProvider.notifier).logout(),
                      child: const Text('Chiqish'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
