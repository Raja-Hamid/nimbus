import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/constants/keys.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/services/forecast_service.dart';

class WeatherService {
  Future<Weather> fetchWeather(Position position) async {
    final Uri uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '${position.latitude}',
      'lon': '${position.longitude}',
      'appid': apiKey,
      'units': 'metric',
    });
    final cityName = _getCityName(position);
    final outlook = _getOutlook(position);
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Weather request failed: ${response.statusCode}');
    }
    return Weather.fromJson(
      jsonDecode(response.body),
      position: position,
      city: await cityName,
      outlook: await outlook,
    );
  }

  /// The name is only a label, so a failed lookup must not fail the weather.
  Future<String?> _getCityName(Position position) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      ).timeout(const Duration(seconds: 5));
      final locality = placemarks.first.locality;
      return locality == null || locality.isEmpty ? null : locality;
    } catch (_) {
      return null;
    }
  }

  /// The current weather is still useful without a forecast, so a failed
  /// lookup must not fail it.
  Future<Outlook?> _getOutlook(Position position) async {
    try {
      return await ForecastService.fetchOutlook(position);
    } catch (_) {
      return null;
    }
  }
}
