import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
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
    final range = _getTodayRange(position);
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Weather request failed: ${response.statusCode}');
    }
    return Weather.fromJson(
      jsonDecode(response.body),
      position: position,
      city: await cityName,
      range: await range,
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

  /// The range is an extra, so a failed lookup must not fail the weather.
  Future<({double min, double max})?> _getTodayRange(Position position) async {
    try {
      return await ForecastService.fetchTodayRange(position);
    } catch (_) {
      return null;
    }
  }

  /// Returns the animation for [weather], based on the condition ID groups at
  /// https://openweathermap.org/weather-conditions.
  String getWeatherCondition(Weather weather) {
    final prefix = weather.isNight ? 'night' : 'day';

    final name = switch (weather.conditionId) {
      >= 200 && < 300 => 'thunderstorm',
      >= 300 && < 400 => '${prefix}_drizzle',
      >= 500 && < 600 => '${prefix}_rain',
      >= 600 && < 700 => 'snow',
      >= 700 && < 800 => 'atmosphere',
      > 800 && < 900 => '${prefix}_clouds',
      _ => '${prefix}_clear',
    };
    return 'assets/lotties/$name.json';
  }
}
