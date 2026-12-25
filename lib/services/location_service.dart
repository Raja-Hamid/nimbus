import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:nimbus/services/load_failure.dart';

class LocationService {
  static Future<Position> getCurrentLocation() async {
    final locationOn = await Geolocator.isLocationServiceEnabled().timeout(
      const Duration(seconds: 5),
      onTimeout: () => true,
    );
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      // The Android plugin never answers if the system cancels the request.
      permission = await Geolocator.requestPermission().timeout(
        const Duration(minutes: 1),
      );
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        // iOS reports the permission as denied when location is off device-wide.
        if (!locationOn) throw const LocationServiceDisabledException();
        throw LocationPermissionException(
          permanent: permission == LocationPermission.deniedForever,
        );
      }
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          // Android asks to turn location on within this call, so leave time to
          // answer.
          timeLimit: Duration(seconds: locationOn ? 20 : 60),
        ),
      );
    } on TimeoutException {
      final recent = await _getRecentPosition();
      if (recent == null) rethrow;
      return recent;
    }
  }

  /// A new GPS fix can take minutes indoors, and an older one is close enough
  /// for weather.
  static Future<Position?> _getRecentPosition() async {
    try {
      final position = await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 5),
      );
      if (position == null) return null;
      final age = DateTime.now().difference(position.timestamp);
      return age < const Duration(hours: 3) ? position : null;
    } catch (_) {
      return null;
    }
  }
}
