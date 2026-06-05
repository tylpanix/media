import 'package:permission_handler/permission_handler.dart' as ph;

class PermissionService {
  Future<ph.PermissionStatus> requestCameraPermission() async {
    final status = await ph.Permission.camera.status;

    if (status.isGranted) {
      return ph.PermissionStatus.granted;
    }

    if (status.isDenied) {
      return await ph.Permission.camera.request();
    }

    return status;
  }

  Future<ph.PermissionStatus> requestGalleryPermission() async {
    final ph.Permission permissionToRequest = ph.Permission.photos;

    final status = await permissionToRequest.status;

    if (status.isGranted || status.isLimited) {
      return ph.PermissionStatus.granted;
    }

    if (status.isDenied) {
      final result = await permissionToRequest.request();
      if (result.isGranted || result.isLimited) {
        return ph.PermissionStatus.granted;
      }
      return result;
    }

    return status;
  }

  Future<void> openAppSettings() async {
    await ph.openAppSettings();
  }
}
