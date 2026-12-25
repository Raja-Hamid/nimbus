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
flutter test test/foo_test.dart --plain-name "test name"   # single test
```

There is no `test/` directory yet, so `flutter test` has nothing to run.

`pubspec.lock` was resolved with Flutter 3.47. With that version, `flutter analyze` and other commands that trigger `pub get` still rewrite tracked files: `analysis_options.yaml` and `ios/Flutter/*.xcconfig`, and create `ios/Podfile`. Check `git status` afterwards and keep those changes out of unrelated commits.

## Architecture

Each feature follows screen → bloc → service → model:

- **Weather**: `WeatherBloc` is provided above `MaterialApp` in `main.dart` and fetches at startup. Pull-to-refresh dispatches `FetchWeather` again.
- **Forecast**: `ForecastBloc` is created inside the `MaterialPageRoute` pushed from `WeatherScreen`, so it is scoped to that route and refetches each time the screen opens.

Both blocs get a position from `LocationService`, then pass it to their service. Blocs reach services directly (static methods, or a `WeatherService` built in a field) with no injection. Tests can still fake everything by setting `GeolocatorPlatform.instance` and `GeocodingPlatform.instance` and wrapping the test in `http.runWithClient`. Events and states are `part` files of their bloc.

Behavior that is easy to miss:

- `LocationService` caches the position in a static field. `WeatherBloc` always asks for a fresh one (`refresh: true`), while the forecast reuses the cached one so that both screens describe the same place.
- Current weather is queried by latitude/longitude. Reverse geocoding only supplies the displayed city name; if it fails or returns `''` (the package never returns null), the `name` from the API response is shown.
- `WeatherSuccess.condition` is a Lottie asset path, while `Weather.condition` is the OpenWeatherMap description text. `WeatherService.getWeatherCondition` maps one to the other.
- That mapping is an ordered chain of substring checks, with rain tested before drizzle, thunderstorm and snow. Descriptions matching several branches take the earliest: "thunderstorm with light rain" and "light rain and snow" both resolve to the rain animation.
- Both blocs convert exceptions to a `LoadFailure` (`lib/services/load_failure.dart`), which holds the user-facing message. `LoadErrorView` shows it with retry and, where relevant, settings buttons.
- A failed refresh keeps the existing weather: the state stays `WeatherSuccess` with `refreshFailure` set, shown as a snackbar. `isRefreshing` is emitted first, which is what makes consecutive identical failures distinct states; `onRefresh` relies on that to finish.

Open-Meteo returns `daily` as one parallel list per variable, not one object per day. `Forecast.listFromJson` zips them, skips days with missing values and maps WMO weather codes to labels; `Forecast.apiFields` is both the request list and what the parser reads. A day's code is its most severe weather, and precipitation includes melted snow. The links at the bottom of the forecast screen are required by Open-Meteo's licence, so keep them visible wherever the data is shown.

## UI conventions

- Sizes use `flutter_screenutil` extensions (`.w`, `.h`, `.sp`, `.r`) against a 412×915 design size set in `main.dart`.
- Screens wrap their content in `BackgroundGradient` on a black `Scaffold`.
- The font family named `SAN FRANCISCO` is actually Sue Ellen Francisco, not Apple's San Francisco.

## Platform notes

- Only Android and iOS are supported targets. The other platform folders are unconfigured `flutter create` output.
- The Gradle, AGP and Kotlin versions are the minimum that Flutter 3.47 accepts, and it warns that they will be dropped.
- Android release builds are signed with the debug key, and the application ID is still `com.example.nimbus`.
