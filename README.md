# Nimbus

A Flutter weather app for Android and iOS. It shows the current weather where you are, plus a 7-day forecast.

## Features

- Current temperature and conditions with animated, day and night artwork
- Sunrise, sunset, and today's high and low
- 7-day forecast with temperatures, rain or snow, wind and chance of rain or snow
- Pull to refresh, which also updates your location

## Setup

You need Flutter 3.47 or newer and a free [OpenWeatherMap API key](https://openweathermap.org/api).

1. Create `lib/constants/keys.dart`. Git ignores it, so your key isn't committed:

   ```dart
   const apiKey = 'your OpenWeatherMap key';
   ```

2. Run the app:

   ```sh
   flutter pub get
   flutter run
   ```

The app needs location permission. On an emulator, set a location first.

## Tests

```sh
flutter test
```

The tests use fake location and network data, but `keys.dart` must exist for the app to compile. Any value works.

## Data sources

- Current weather: [OpenWeatherMap](https://openweathermap.org/)
- Forecast, and today's high and low: [Open-Meteo](https://open-meteo.com/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Its free API is for non-commercial use only, so an app with ads or subscriptions needs a paid plan.
