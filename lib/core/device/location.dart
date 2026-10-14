import 'package:geolocator/geolocator.dart';

class LocationData {
  LocationData({required this.lat, required this.lng, required this.accuracy, required this.isMocked});

  final double lat;
  final double lng;
  final double accuracy;
  final bool isMocked;

  Map<String, String> toForm() => {
        'lat': lat.toString(),
        'lng': lng.toString(),
        'accuracy': accuracy.toString(),
        // Server tekshiradi; isMocked hamma soxta GPS ilovalarini aniqlamaydi (ma'lum cheklov).
        'is_mock': isMocked.toString(),
      };
}

class LocationFailure implements Exception {
  LocationFailure(this.message, {this.openSettings = false});

  final String message;
  final bool openSettings;
}

Future<LocationData> currentLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw LocationFailure("Telefonda joylashuv (GPS) o'chirilgan. Uni yoqing.", openSettings: true);
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied) {
    throw LocationFailure('Joylashuvga ruxsat berilmadi. Davomat uchun joylashuv kerak.');
  }
  if (permission == LocationPermission.deniedForever) {
    throw LocationFailure("Joylashuvga ruxsat sozlamalarda o'chirilgan.", openSettings: true);
  }
  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: AndroidSettings(accuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 20)),
    );
    return LocationData(
      lat: position.latitude,
      lng: position.longitude,
      accuracy: position.accuracy,
      isMocked: position.isMocked,
    );
  } on Exception {
    throw LocationFailure("Joylashuvni aniqlab bo'lmadi. Ochiqroq joyga chiqib, qayta urinib ko'ring.");
  }
}

Future<void> openLocationSettings() => Geolocator.openLocationSettings();
