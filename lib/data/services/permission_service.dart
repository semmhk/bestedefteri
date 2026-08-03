import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<PermissionStatus> checkMicrophonePermission() async {
    return await Permission.microphone.status;
  }

  static Future<PermissionStatus> requestMicrophonePermission() async {
    return await Permission.microphone.request();
  }

  static Future<bool> openSettings() async {
    return await openAppSettings();
  }
}
