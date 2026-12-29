/// The kinds of weather that Nimbus draws differently.
enum Sky {
  clear,
  partlyCloudy,
  cloudy,
  fog,
  rain,
  snow,
  thunder;

  /// Whether rain or snow falls.
  bool get isWet => this == rain || this == snow || this == thunder;

  /// See the WMO weather codes at https://open-meteo.com/en/docs.
  factory Sky.fromWmo(int code) => switch (code) {
    0 || 1 => clear,
    2 => partlyCloudy,
    45 || 48 => fog,
    >= 51 && <= 67 || >= 80 && <= 82 => rain,
    >= 71 && <= 77 || 85 || 86 => snow,
    >= 95 => thunder,
    _ => cloudy,
  };

  /// See https://openweathermap.org/weather-conditions.
  factory Sky.fromOpenWeather(int id) => switch (id) {
    >= 200 && < 300 => thunder,
    >= 300 && < 600 => rain,
    >= 600 && < 700 => snow,
    // Squalls and tornadoes share this group but bring dark cloud, not haze.
    771 || 781 => cloudy,
    >= 700 && < 800 => fog,
    801 || 802 => partlyCloudy,
    803 || 804 => cloudy,
    _ => clear,
  };
}

/// Labels for the WMO weather codes at https://open-meteo.com/en/docs.
String wmoLabel(int code) => switch (code) {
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
