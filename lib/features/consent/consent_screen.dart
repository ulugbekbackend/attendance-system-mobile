import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_error.dart';
import '../attendance/attendance_repository.dart';
import '../auth/session.dart';
import '../profile/me_provider.dart';

final _consentTextProvider = FutureProvider.autoDispose((ref) => ref.read(attendanceRepositoryProvider).consentText());

/// Biometrik ma'lumotga rozilik. Matn va versiya backend'dan keladi (admin o'zgartiradi).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _busy = false;

  Future<void> _agree(int version) async {
    setState(() => _busy = true);
    try {
      await ref.read(attendanceRepositoryProvider).giveConsent(version);
      ref.invalidate(meProvider);
    } on ApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      ref.invalidate(_consentTextProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final consent = ref.watch(_consentTextProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rozilik'),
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
        data: (data) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Text(data.text, style: Theme.of(context).textTheme.bodyLarge),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _busy ? null : () => _agree(data.version),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: _busy ? const CircularProgressIndicator() : const Text('Roziman'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
