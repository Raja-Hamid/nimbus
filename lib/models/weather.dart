import 'dart:math';

import 'package:geolocator/geolocator.dart';

class Weather {
  /// Where this weather is for.
  final Position position;
  final String city;
  final double temperature;

  /// Today's highest and lowest temperature, if known.
  final double? tempMax;
  final double? tempMin;
  final String condition;

  /// See https://openweathermap.org/weather-conditions.
  final int conditionId;
  final String phase;
  final bool isNight;

  /// Null when the sun doesn't rise or set that day, as near the poles.
  final DateTime? sunrise;
  final DateTime? sunset;

  Weather({
    required this.position,
    required this.city,
    required this.temperature,
    required this.tempMax,
    required this.tempMin,
    required this.condition,
    required this.conditionId,
    required this.phase,
    required this.isNight,
    required this.sunrise,
    required this.sunset,
  });

  /// [city] is shown instead of the place name in the response. [range] is
  /// today's temperature range, which the response doesn't include: its
  /// `temp_min` and `temp_max` describe the current moment.
  factory Weather.fromJson(
    Map<String, dynamic> json, {
    required Position position,
    String? city,
    ({double min, double max})? range,
  }) {
    final double temperature = json['main']['temp'].toDouble();
    final DateTime currentTime = DateTime.fromMillisecondsSinceEpoch(
      json['dt'] * 1000,
    );

    DateTime? parseSunTime(int? seconds) =>
        seconds == null || seconds == 0
            ? null
            : DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

    String getPhase(DateTime now) {
      final hour = now.hour;
      if (hour >= 5 && hour < 12) return 'morning';
      if (hour >= 12 && hour < 17) return 'afternoon';
      if (hour >= 17 && hour < 20) return 'evening';
      return 'night';
    }

    return Weather(
      position: position,
      city: city ?? json['name'],
      temperature: temperature,
      // The range comes from another provider, so it may miss the current
      // temperature slightly.
      tempMax: range == null ? null : max(range.max, temperature),
      tempMin: range == null ? null : min(range.min, temperature),
      condition: json['weather'][0]['description'],
      conditionId: json['weather'][0]['id'],
      phase: getPhase(currentTime),
      // Icon names end in "d" for day or "n" for night.
      isNight: json['weather'][0]['icon'].endsWith('n'),
      sunrise: parseSunTime(json['sys']['sunrise']),
      sunset: parseSunTime(json['sys']['sunset']),
    );
  }
}
