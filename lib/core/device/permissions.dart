import 'package:permission_handler/permission_handler.dart';

enum PermissionState { granted, denied, permanentlyDenied }

Future<PermissionState> ensureCameraPermission() async {
  var status = await Permission.camera.status;
  if (!status.isGranted) status = await Permission.camera.request();
  if (status.isGranted) return PermissionState.granted;
  return status.isPermanentlyDenied ? PermissionState.permanentlyDenied : PermissionState.denied;
}

Future<bool> openSettings() => openAppSettings();
