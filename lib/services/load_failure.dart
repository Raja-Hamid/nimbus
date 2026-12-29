import 'dart:async';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Why loading weather or the forecast failed, in terms the user can act on.
enum LoadFailure {
  permissionDenied(
    'Nimbus needs your location',
    'It uses your location to find the weather where you are. Try again and allow it when asked.',
  ),
  permissionDeniedForever(
    'Location access is off for Nimbus',
    'Try again, or allow location for Nimbus in Settings.',
  ),
  locationOff(
    "Your location isn't available",
    'Check that location is turned on for this device, then try again.',
  ),
  timeout(
    'This is taking too long',
    'Your location or connection is slow to respond. Try again in a moment.',
  ),
  connection(
    "Can't reach the weather service",
    'Check your internet connection, then try again.',
  ),
  unknown(
    "The weather didn't load",
    'The weather service sent an unexpected reply. Try again in a moment.',
  );

  const LoadFailure(this.title, this.message);

  final String title;

  /// What the user can do about it.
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
