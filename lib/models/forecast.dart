class Forecast {
  /// The Open-Meteo daily variables that [Forecast.listFromJson] reads.
  static const apiFields = [
    'weather_code',
    'temperature_2m_mean',
    'temperature_2m_min',
    'temperature_2m_max',
    'precipitation_sum',
    'precipitation_probability_max',
    'wind_speed_10m_max',
  ];

  final DateTime day;
  final double tAvg, tMin, tMax;

  /// Rain and melted snow, in mm.
  final double precipitation;

  /// Highest hourly chance of rain or snow, in percent, if known.
  final int? precipitationChance;

  /// Highest wind speed, in km/h.
  final double maxWind;
  final String conditionLabel;

  Forecast({
    required this.day,
    required this.tAvg,
    required this.tMin,
    required this.tMax,
    required this.precipitation,
    required this.precipitationChance,
    required this.maxWind,
    required this.conditionLabel,
  });

  /// Parses Open-Meteo's `daily` object, which holds one list per variable.
  /// Days with missing values are left out.
  static List<Forecast> listFromJson(Map<String, dynamic> daily) {
    final days = daily['time'] as List;
    final forecast = <Forecast>[];
    for (var i = 0; i < days.length; i++) {
      num? value(String field) => (daily[field] as List)[i] as num?;

      final code = value('weather_code');
      final tAvg = value('temperature_2m_mean');
      final tMin = value('temperature_2m_min');
      final tMax = value('temperature_2m_max');
      final precipitation = value('precipitation_sum');
      final maxWind = value('wind_speed_10m_max');
      if (code == null ||
          tAvg == null ||
          tMin == null ||
          tMax == null ||
          precipitation == null ||
          maxWind == null) {
        continue;
      }
      forecast.add(
        Forecast(
          day: DateTime.parse(days[i]),
          tAvg: tAvg.toDouble(),
          tMin: tMin.toDouble(),
          tMax: tMax.toDouble(),
          precipitation: precipitation.toDouble(),
          precipitationChance: value('precipitation_probability_max')?.round(),
          maxWind: maxWind.toDouble(),
          conditionLabel: _labelFor(code.toInt()),
        ),
      );
    }
    return forecast;
  }

  /// Labels for the WMO weather codes listed at https://open-meteo.com/en/docs.
  static String _labelFor(int code) => switch (code) {
    0 => 'Clear',
    1 => 'Mostly clear',
    2 => 'Partly cloudy',
    3 => 'Overcast',
    45 || 48 => 'Fog',
    51 || 53 || 55 => 'Drizzle',
    56 || 57 => 'Freezing drizzle',
    61 => 'Light rain',
    63 => 'Rain',
    65 => 'Heavy rain',
    66 || 67 => 'Freezing rain',
    71 => 'Light snow',
    73 || 77 => 'Snow',
    75 => 'Heavy snow',
    80 || 81 => 'Rain showers',
    82 => 'Heavy showers',
    85 || 86 => 'Snow showers',
    95 || 97 => 'Thunderstorm',
    96 || 99 => 'Thunderstorm, hail',
    _ => 'Unknown',
  };
}
