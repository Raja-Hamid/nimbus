import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/constants/keys.dart';
import 'package:nimbus/models/weather.dart';

class WeatherService {
  Future<Weather> fetchWeather(Position position) async {
    final Uri uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '${position.latitude}',
      'lon': '${position.longitude}',
      'appid': apiKey,
      'units': 'metric',
    });
    final cityName = _getCityName(position);
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Weather request failed: ${response.statusCode}');
    }
    return Weather.fromJson(jsonDecode(response.body), city: await cityName);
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

  String getWeatherCondition(Weather weather) {
    final String condition = weather.condition.toLowerCase();
    final isNight =
        weather.lastUpdated.isBefore(weather.sunrise) ||
        weather.lastUpdated.isAfter(weather.sunset);

    String prefix = isNight ? 'night' : 'day';

    if (condition.contains('clear sky')) {
      return 'assets/lotties/${prefix}_clear.json';
    } else if (condition.toLowerCase().contains('light rain') ||
        condition.toLowerCase().contains('moderate rain') ||
        condition.toLowerCase().contains('heavy intensity rain') ||
        condition.toLowerCase().contains('very heavy rain') ||
        condition.toLowerCase().contains('extreme rain') ||
        condition.toLowerCase().contains('freezing rain') ||
        condition.toLowerCase().contains('light intensity shower rain') ||
        condition.toLowerCase().contains('shower rain') ||
        condition.toLowerCase().contains('heavy intensity shower rain') ||
        condition.toLowerCase().contains('ragged shower rain')) {
      return 'assets/lotties/${prefix}_rain.json';
    } else if (condition.toLowerCase().contains('light intensity drizzle') ||
        condition.toLowerCase().contains('drizzle') ||
        condition.toLowerCase().contains('heavy intensity drizzle') ||
        condition.toLowerCase().contains('light intensity drizzle rain') ||
        condition.toLowerCase().contains('drizzle rain') ||
        condition.toLowerCase().contains('heavy intensity drizzle rain') ||
        condition.toLowerCase().contains('shower rain and drizzle') ||
        condition.toLowerCase().contains('heavy shower rain and drizzle') ||
        condition.toLowerCase().contains('heavy shower rain and drizzle')) {
      return 'assets/lotties/${prefix}_drizzle.json';
    } else if (condition.toLowerCase().contains(
          'thunderstorm with light rain',
        ) ||
        condition.toLowerCase().contains('thunderstorm with rain') ||
        condition.toLowerCase().contains('thunderstorm with heavy rain') ||
        condition.toLowerCase().contains('light thunderstorm') ||
        condition.toLowerCase().contains('thunderstorm') ||
        condition.toLowerCase().contains('heavy thunderstorm') ||
        condition.toLowerCase().contains('ragged thunderstorm') ||
        condition.toLowerCase().contains('thunderstorm with light drizzle') ||
        condition.toLowerCase().contains('thunderstorm with drizzle') ||
        condition.toLowerCase().contains('thunderstorm with heavy drizzle')) {
      return 'assets/lotties/thunderstorm.json';
    } else if (condition.toLowerCase().contains('light snow') ||
        condition.toLowerCase().contains('snow') ||
        condition.toLowerCase().contains('heavy snow') ||
        condition.toLowerCase().contains('sleet') ||
        condition.toLowerCase().contains('light shower sleet') ||
        condition.toLowerCase().contains('shower sleet') ||
        condition.toLowerCase().contains('light rain and snow') ||
        condition.toLowerCase().contains('rain and snow') ||
        condition.toLowerCase().contains('light shower snow') ||
        condition.toLowerCase().contains('shower snow') ||
        condition.toLowerCase().contains('heavy shower snow')) {
      return 'assets/lotties/snow.json';
    } else if (condition.toLowerCase().contains('few clouds') ||
        condition.toLowerCase().contains('scattered clouds') ||
        condition.toLowerCase().contains('broken clouds') ||
        condition.toLowerCase().contains('overcast clouds')) {
      return 'assets/lotties/${prefix}_clouds.json';
    } else if (condition.toLowerCase().contains('mist') ||
        condition.toLowerCase().contains('smoke') ||
        condition.toLowerCase().contains('haze') ||
        condition.toLowerCase().contains('dust whirls') ||
        condition.toLowerCase().contains('fog') ||
        condition.toLowerCase().contains('sand') ||
        condition.toLowerCase().contains('volcanic ash') ||
        condition.toLowerCase().contains('squalls') ||
        condition.toLowerCase().contains('tornado')) {
      return 'assets/lotties/atmosphere.json';
    } else {
      return 'assets/lotties/${prefix}_clear.json';
    }
  }
}
