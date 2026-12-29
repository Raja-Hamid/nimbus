import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';

/// Hours from the current one on, and days from today on.
typedef Outlook = ({List<Hour> hours, List<Forecast> days});

class Weather {
  /// Where this weather is for.
  final Position position;
  final String city;

  /// When this weather was loaded, on the device's clock.
  final DateTime loadedAt;

  /// The current hour, followed by the next ones if the forecast loaded.
  final List<Hour> hours;

  /// What the forecast says for the current hour, which can be a few degrees
  /// from the measured temperature in [now].
  final double? forecastTemperature;

  /// Today and the days after it. Empty if the forecast didn't load.
  final List<Forecast> days;

  /// In percent.
  final int? humidity;

  /// In km/h.
  final double? windSpeed;

  /// Where the wind comes from, in degrees clockwise from north.
  final double? windDirection;

  /// In the same form as [Hour.time]. Null when the sun doesn't rise or set
  /// that day, as near the poles.
  final DateTime? sunrise, sunset;

  Weather({
    required this.position,
    required this.city,
    required this.loadedAt,
    required this.hours,
    required this.forecastTemperature,
    required this.days,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.sunrise,
    required this.sunset,
  });

  Hour get now => hours.first;

  bool get hasForecast => days.isNotEmpty && hours.length > 1;

  /// Parses OpenWeatherMap's current weather. [city] is shown instead of the
  /// place name in the response.
  factory Weather.fromJson(
    Map<String, dynamic> json, {
    required Position position,
    String? city,
    Outlook? outlook,
  }) {
    // To the clock of the place, in the same form as [Hour.time].
    final int offset = json['timezone'] ?? 0;
    DateTime? parseTime(int? seconds) =>
        seconds == null || seconds == 0
            ? null
            : DateTime.fromMillisecondsSinceEpoch(
              (seconds + offset) * 1000,
              isUtc: true,
            );

    final main = json['main'];
    final condition = json['weather'][0];
    final double temperature = main['temp'].toDouble();
    final sky = Sky.fromOpenWeather(condition['id']);
    final description = condition['description'] as String;
    final forecastNow = outlook?.hours.firstOrNull;

    // The two providers can disagree about the current hour, so what is
    // measured now replaces the forecast for it.
    final now = Hour(
      time: forecastNow?.time ?? parseTime(json['dt'])!,
      temperature: temperature,
      feelsLike: (main['feels_like'] as num?)?.toDouble(),
      precipitation:
          ((json['rain']?['1h'] ?? json['snow']?['1h']) as num?)?.toDouble() ??
          forecastNow?.precipitation ??
          0,
      precipitationChance: null,
      cloudCover:
          (((json['clouds']?['all'] as num?) ?? 0) / 100)
              .clamp(0, 1)
              .toDouble(),
      // Icon names end in "d" for day or "n" for night.
      isDay: !condition['icon'].endsWith('n'),
      sky: sky,
      label: description[0].toUpperCase() + description.substring(1),
    );

    return Weather(
      position: position,
      city:
          city ??
          switch (json['name']) {
            final String name when name.isNotEmpty => name,
            // At sea, for example.
            _ => 'Your location',
          },
      loadedAt: DateTime.now(),
      hours: [now, ...?outlook?.hours.skip(1)],
      forecastTemperature: forecastNow?.temperature,
      days: [
        for (final (i, day) in (outlook?.days ?? const <Forecast>[]).indexed)
          i == 0 && _isSameDay(day.day, now.time)
              ? day.including(temperature)
              : day,
      ],
      humidity: (main['humidity'] as num?)?.round(),
      // Metres per second to km/h.
      windSpeed: switch (json['wind']?['speed']) {
        final num speed => speed * 3.6,
        _ => null,
      },
      windDirection: (json['wind']?['deg'] as num?)?.toDouble(),
      sunrise: parseTime(json['sys']['sunrise']),
      sunset: parseTime(json['sys']['sunset']),
    );
  }
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

extension on Forecast {
  /// The range comes from another provider, so it may miss the current
  /// temperature slightly.
  Forecast including(double temperature) => Forecast(
    day: day,
    tMin: min(tMin, temperature),
    tMax: max(tMax, temperature),
    precipitation: precipitation,
    precipitationChance: precipitationChance,
    maxWind: maxWind,
    sunrise: sunrise,
    sunset: sunset,
    uvMax: uvMax,
    sky: sky,
    conditionLabel: conditionLabel,
  );
}
