import 'package:flutter/material.dart';

import '../device/location.dart';
import '../device/permissions.dart';

Future<void> showMessage(BuildContext context, String message, {String title = 'Diqqat'}) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tushunarli'))],
      ),
    );

/// Ruxsat yoki GPS o'chirilganda: tushuntirish + sozlamalarga yo'naltirish.
Future<void> showSettingsDialog(BuildContext context, String message, {bool location = false}) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ruxsat kerak'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Bekor qilish')),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              location ? openLocationSettings() : openSettings();
            },
            child: const Text('Sozlamalarni ochish'),
          ),
        ],
      ),
    );

/// Kamera ruxsati: berilgan bo'lsa true; aks holda tushuntirish ko'rsatiladi.
Future<bool> ensureCamera(BuildContext context) async {
  final state = await ensureCameraPermission();
  if (state == PermissionState.granted) return true;
  if (!context.mounted) return false;
  if (state == PermissionState.permanentlyDenied) {
    await showSettingsDialog(context, "Kameraga ruxsat sozlamalarda o'chirilgan. Davomat uchun selfi kerak.");
  } else {
    await showMessage(context, 'Davomatni qayd etish uchun kameraga ruxsat bering.');
  }
  return false;
}

/// Joylashuv: muvaffaqiyatda ma'lumot, aks holda tushuntirish va null.
Future<LocationData?> obtainLocation(BuildContext context) async {
  try {
    return await currentLocation();
  } on LocationFailure catch (failure) {
    if (!context.mounted) return null;
    if (failure.openSettings) {
      await showSettingsDialog(context, failure.message, location: true);
    } else {
      await showMessage(context, failure.message);
    }
    return null;
  }
}
