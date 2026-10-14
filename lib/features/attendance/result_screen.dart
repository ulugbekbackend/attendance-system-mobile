import 'package:flutter/material.dart';

import '../../core/time.dart';
import '../../core/widgets/dialogs.dart';
import 'attendance.dart';

/// Natija: muvaffaqiyat yoki xato sababi (matn backend'dan, mantiq `code` bo'yicha).
/// `pop(true)` — "Qayta urinish".
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.result});

  final CheckResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ok = result.success;
    final record = result.attendance;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(ok ? Icons.check_circle : Icons.cancel, size: 120, color: ok ? Colors.green : theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(
                ok ? 'Qayd etildi' : 'Qayd etilmadi',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(result.message, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              if (record != null) ...[
                const SizedBox(height: 16),
                Text(_summary(record), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
              ],
              const Spacer(),
              if (result.code == 'mock_location')
                OutlinedButton(
                  onPressed: () => showMessage(
                    context,
                    "Telefoningizda joylashuvni o'zgartiruvchi ilova (Fake GPS va h.k.) yoki dasturchi sozlamalaridagi "
                    "'Mock location' yoqilgan. Uni o'chirib, qayta urinib ko'ring.",
                  ),
                  child: const Text('Nima qilish kerak?'),
                ),
              if (result.canRetry) ...[
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  child: const Text('Qayta urinish'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('Bosh sahifa'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _summary(Attendance record) {
    if (record.checkOutAt != null) {
      final note = record.leftEarly
          ? ', ${formatDuration(record.earlyLeaveMinutes)} erta'
          : (record.overtimeMinutes > 0 ? ', ${formatDuration(record.overtimeMinutes)} ortiq' : '');
      return 'Ketish: ${formatTime(record.checkOutAt)}$note';
    }
    final note = record.isLate ? ', ${formatDuration(record.lateMinutes)} kechikish' : ", o'z vaqtida";
    return 'Kelish: ${formatTime(record.checkInAt)}$note';
  }
}
