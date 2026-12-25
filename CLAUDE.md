# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Nimbus is a Flutter weather app: current conditions from OpenWeatherMap, plus a 7-day forecast from Open-Meteo.

## Setup

`lib/constants/keys.dart` is gitignored but imported by `WeatherService`, so a fresh clone does not compile until it exists:

```dart
const apiKey = '<OpenWeatherMap API key>';
```

The forecast needs no key: it uses Open-Meteo's free API, which allows non-commercial use only (no ads or subscriptions).

## Commands

```sh
flutter pub get
flutter run
flutter analyze                 # flutter_lints defaults
dart format lib
flutter build apk
flutter test
flutter test test/weather_test.dart --plain-name "test name"   # single test
```

`pubspec.lock` was resolved with Flutter 3.47. With that version, `flutter analyze` and other commands that trigger `pub get` still rewrite `analysis_options.yaml`. Check `git status` afterwards and keep those changes out of unrelated commits.

## Architecture

Each feature follows screen → bloc → service → model:

- **Weather**: `WeatherBloc` is provided above `MaterialApp` in `main.dart` and fetches at startup. Pull-to-refresh dispatches `FetchWeather` again.
- **Forecast**: `ForecastBloc` is created inside the `MaterialPageRoute` pushed from `WeatherScreen`, so it is scoped to that route and refetches each time the screen opens.

`WeatherBloc` gets a position from `LocationService`; both blocs pass a position to their service. Blocs reach services directly (static methods, or a `WeatherService` built in a field) with no injection. Tests fake everything through `GeolocatorPlatform.instance`, `GeocodingPlatform.instance` and `http.runWithClient`; see `test/support.dart`. Events and states are `part` files of their bloc.

Behavior that is easy to miss:

- `ForecastBloc` is given the position stored on the displayed `Weather`, so both screens describe the same place even after a failed refresh.
- `LocationService` puts time limits on the plugin calls that may never complete on Android. Keep `geolocator_android` at 5.2.1 or newer: older versions can freeze the app when a location request times out. When a new fix takes too long it uses the last known position if that is under three hours old.
- Current weather is queried by latitude/longitude. Reverse geocoding only supplies the displayed city name; if it fails or returns `''` (the package never returns null), the `name` from the API response is shown.
- `WeatherSuccess.condition` is a Lottie asset path, while `Weather.condition` is the OpenWeatherMap description text. `WeatherService.getWeatherCondition` picks the path from `Weather.conditionId`.
- The home screen's Temp Max and Temp Min come from Open-Meteo, because OpenWeatherMap's `temp_max` and `temp_min` only describe the current moment. They are null, shown as a dash, if that request fails; it must not fail the weather.
- Both blocs convert exceptions to a `LoadFailure` (`lib/services/load_failure.dart`), which holds the user-facing message. `LoadErrorView` shows it with retry and, where relevant, settings buttons.
- A failed refresh keeps the existing weather: the state stays `WeatherSuccess` with `refreshFailure` set, shown as a snackbar. `isRefreshing` is emitted first, which is what makes consecutive identical failures distinct states; `onRefresh` relies on that to finish.

Open-Meteo returns `daily` as one parallel list per variable, not one object per day. `Forecast.listFromJson` zips them, skips days with missing values and maps WMO weather codes to labels; `Forecast.apiFields` is both the request list and what the parser reads. A day's code is its most severe weather, and precipitation includes melted snow. `OpenMeteoCredit` is required by Open-Meteo's licence, so show it wherever the data is shown.

## UI conventions

- Sizes use `flutter_screenutil` extensions (`.w`, `.h`, `.sp`, `.r`) against a 412×915 design size set in `main.dart`.
- Screens wrap their content in `BackgroundGradient` on a black `Scaffold`.
- The font family named `SAN FRANCISCO` is actually Sue Ellen Francisco, not Apple's San Francisco.

## Platform notes

- Only Android and iOS (15 or newer) are supported targets. iOS plugins use Swift Package Manager, so CocoaPods is not needed. The other platform folders are unconfigured `flutter create` output.
- The Gradle, AGP and Kotlin versions are the minimum that Flutter 3.47 accepts, and it warns that they will be dropped.
- The app ID is `tech.zephyro.nimbus` on Android and iOS. Android release builds are still signed with the debug key.
