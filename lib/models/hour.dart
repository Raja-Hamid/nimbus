import 'package:nimbus/models/sky.dart';

/// The weather at one hour.
class Hour {
  /// The Open-Meteo hourly variables that [Hour.listFromJson] reads.
  static const apiFields = [
    'temperature_2m',
    'apparent_temperature',
    'precipitation_probability',
    'precipitation',
    'weather_code',
    'cloud_cover',
    'is_day',
  ];

  /// On the clock of the place, held as UTC so that the device's time zone and
  /// daylight saving don't change it.
  final DateTime time;
  final double temperature;
  final double? feelsLike;

  /// Rain and melted snow, in mm.
  final double precipitation;

  /// Chance of rain or snow, in percent, if known.
  final int? precipitationChance;

  /// From 0 for a clear sky to 1 for full cover.
  final double cloudCover;
  final bool isDay;
  final Sky sky;
  final String label;

  const Hour({
    required this.time,
    required this.temperature,
    required this.feelsLike,
    required this.precipitation,
    required this.precipitationChance,
    required this.cloudCover,
    required this.isDay,
    required this.sky,
    required this.label,
  });

  /// Whether rain or snow is likely enough to mention and draw.
  bool get isWet => sky.isWet && (precipitationChance ?? 100) >= 30;

  /// Parses Open-Meteo's `hourly` object, which holds one list per variable.
  /// Stops at the first gap, because the hours are drawn as one line.
  static List<Hour> listFromJson(Map<String, dynamic> hourly) {
    final times = hourly['time'] as List;
    final hours = <Hour>[];
    for (var i = 0; i < times.length; i++) {
      num? value(String field) => (hourly[field] as List)[i] as num?;

      final temperature = value('temperature_2m');
      final code = value('weather_code')?.toInt();
      if (temperature == null || code == null) break;
      hours.add(
        Hour(
          time: DateTime.parse('${times[i]}Z'),
          temperature: temperature.toDouble(),
          feelsLike: value('apparent_temperature')?.toDouble(),
          precipitation: value('precipitation')?.toDouble() ?? 0,
          precipitationChance: value('precipitation_probability')?.round(),
          cloudCover: ((value('cloud_cover') ?? 0) / 100).clamp(0.0, 1.0),
          isDay: value('is_day') != 0,
          sky: Sky.fromWmo(code),
          label: wmoLabel(code),
        ),
      );
    }
    return hours;
  }
}
