import 'package:geolocator/geolocator.dart';
import 'package:nimbus/services/load_failure.dart';

class LocationService {
  static Position? _cachedPosition;

  /// Returns the last position found in this session, or looks it up again if
  /// there is none or [refresh] is true.
  static Future<Position> getCurrentLocation({bool refresh = false}) async {
    if (!refresh && _cachedPosition != null) return _cachedPosition!;

    final locationOn = await Geolocator.isLocationServiceEnabled();
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        // iOS reports the permission as denied when location is off device-wide.
        if (!locationOn) throw const LocationServiceDisabledException();
        throw LocationPermissionException(
          permanent: permission == LocationPermission.deniedForever,
        );
      }
    }
    _cachedPosition = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        // Android asks to turn location on within this call, so leave time to
        // answer.
        timeLimit: Duration(seconds: locationOn ? 20 : 60),
      ),
    );
    return _cachedPosition!;
  }
}
