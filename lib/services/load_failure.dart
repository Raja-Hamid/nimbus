import 'dart:async';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Why loading weather or the forecast failed, in terms the user can act on.
enum LoadFailure {
  permissionDenied('Nimbus needs your location to show the weather.'),
  permissionDeniedForever(
    "Nimbus isn't allowed to use your location. Try again, or allow it in Settings.",
  ),
  locationOff(
    "Couldn't get your location. Check that location is turned on for this device, then try again.",
  ),
  timeout('This is taking too long. Please try again.'),
  connection("Couldn't connect. Check your internet connection and try again."),
  unknown('Something went wrong. Please try again.');

  const LoadFailure(this.message);

  final String message;

  factory LoadFailure.from(Object error) => switch (error) {
    LocationPermissionException(permanent: true) => permissionDeniedForever,
    LocationPermissionException() => permissionDenied,
    LocationServiceDisabledException() => locationOff,
    TimeoutException() => timeout,
    http.ClientException() || IOException() => connection,
    _ => unknown,
  };
}

class LocationPermissionException implements Exception {
  /// True when the plugin reports that the system won't prompt again. Android
  /// also reports this if the first prompt was dismissed without an answer.
  final bool permanent;

  const LocationPermissionException({required this.permanent});
}
