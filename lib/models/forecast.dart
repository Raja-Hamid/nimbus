import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';

/// One day of the forecast.
class Forecast {
  /// The Open-Meteo daily variables that [Forecast.listFromJson] reads.
  static const apiFields = [
    'weather_code',
    'temperature_2m_min',
    'temperature_2m_max',
    'precipitation_sum',
    'precipitation_probability_max',
    'wind_speed_10m_max',
    'sunrise',
    'sunset',
    'uv_index_max',
  ];

  /// Midnight, in the same form as [Hour.time].
  final DateTime day;
  final double tMin, tMax;

  /// Rain and melted snow, in mm.
  final double precipitation;

  /// Highest hourly chance of rain or snow, in percent, if known.
  final int? precipitationChance;

  /// Highest wind speed, in km/h.
  final double maxWind;

  /// Null when the sun doesn't rise or set that day, as near the poles.
  final DateTime? sunrise, sunset;
  final double? uvMax;
  final Sky sky;
  final String conditionLabel;

  const Forecast({
    required this.day,
    required this.tMin,
    required this.tMax,
    required this.precipitation,
    required this.precipitationChance,
    required this.maxWind,
    required this.sunrise,
    required this.sunset,
    required this.uvMax,
    required this.sky,
    required this.conditionLabel,
  });

  /// Parses Open-Meteo's `daily` object, which holds one list per variable.
  /// Days with missing values are left out.
  static List<Forecast> listFromJson(Map<String, dynamic> daily) {
    final days = daily['time'] as List;
    final forecast = <Forecast>[];
    for (var i = 0; i < days.length; i++) {
      num? value(String field) => (daily[field] as List)[i] as num?;

      final code = value('weather_code')?.toInt();
      final tMin = value('temperature_2m_min');
      final tMax = value('temperature_2m_max');
      final precipitation = value('precipitation_sum');
      final maxWind = value('wind_speed_10m_max');
      if (code == null ||
          tMin == null ||
          tMax == null ||
          precipitation == null ||
          maxWind == null) {
        continue;
      }
      final day = DateTime.parse('${days[i]}T00:00Z');
      final sunrise = _sunTime(daily['sunrise'], i);
      final sunset = _sunTime(daily['sunset'], i);
      final sunUp =
          sunrise != null &&
          sunset != null &&
          sunset.isAfter(sunrise) &&
          // Open-Meteo reports polar days and nights as whole days.
          sunset.difference(sunrise) < const Duration(hours: 24);
      forecast.add(
        Forecast(
          day: day,
          tMin: tMin.toDouble(),
          tMax: tMax.toDouble(),
          precipitation: precipitation.toDouble(),
          precipitationChance: value('precipitation_probability_max')?.round(),
          maxWind: maxWind.toDouble(),
          sunrise: sunUp ? sunrise : null,
          sunset: sunUp ? sunset : null,
          uvMax: value('uv_index_max')?.toDouble(),
          sky: Sky.fromWmo(code),
          conditionLabel: wmoLabel(code),
        ),
      );
    }
    return forecast;
  }

  static DateTime? _sunTime(List values, int i) =>
      DateTime.tryParse('${values[i]}Z');
}
