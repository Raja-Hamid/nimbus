# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Nimbus is a Flutter weather app with one screen: current conditions from OpenWeatherMap, and the next 24 hours and seven days from Open-Meteo.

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

`pubspec.lock` was resolved with Flutter 3.50. With that version, `flutter analyze` and other commands that trigger `pub get` still rewrite `analysis_options.yaml`. Check `git status` afterwards and keep those changes out of unrelated commits.

## Architecture

`WeatherBloc` is provided above `MaterialApp` in `main.dart` and fetches at startup. Pull-to-refresh dispatches `FetchWeather` again, and so does returning to the app after 20 minutes. It gets a position from `LocationService` and passes it to `WeatherService`, which loads the current weather, the place name and the outlook (`ForecastService`) together into one `Weather`.

There is no injection. Tests fake everything through `GeolocatorPlatform.instance`, `GeocodingPlatform.instance`, `UrlLauncherPlatform.instance` and `http.runWithClient`; see `test/support.dart`. Events and states are `part` files of their bloc.

Behavior that is easy to miss:

- `LocationService` puts time limits on the plugin calls that may never complete on Android. Keep `geolocator_android` at 5.2.1 or newer: older versions can freeze the app when a location request times out. When a new fix takes too long it uses the last known position if that is under three hours old.
- Reverse geocoding only supplies the displayed city name; if it fails or returns `''` (the package never returns null), the `name` from the API response is shown, or "Your location" if that is empty too.
- The outlook is optional and must not fail the weather. Without it `Weather.hours` holds only the current hour, `days` is empty, and the screen offers to load it.
- `Weather.now` (`hours.first`) is OpenWeatherMap's measurement; later hours are Open-Meteo's forecast. The two can differ by several degrees, so the ridge is drawn from `forecastTemperature` instead to avoid a false cliff.
- `Hour.time`, `Forecast.day` and all sunrises and sunsets are on the clock of the place, held as UTC `DateTime`s so that the device's time zone can't shift them. Only `Weather.loadedAt` is device time.
- Exceptions become a `LoadFailure` (`lib/services/load_failure.dart`), which holds the user-facing title and message. `LoadErrorView` shows it with retry and, where relevant, settings buttons.
- A failed refresh keeps the existing weather: the state stays `WeatherSuccess` with `refreshFailure` set, shown as a snackbar. `isRefreshing` is emitted first, which is what makes consecutive identical failures distinct states; `_refresh` relies on that to finish.

Open-Meteo returns one parallel list per variable, not one object per hour or day. `Hour.listFromJson` and `Forecast.listFromJson` zip them; their `apiFields` are both the request list and what the parser reads. A day's code is its most severe weather, and precipitation includes melted snow. `DataCredits` shows the links that OpenWeather and Open-Meteo require, so keep it wherever their data is shown.

## The landscape

`lib/ui/landscape` draws the coming 24 hours: time runs left to right and the ridge is the temperature. Everything drawn stands for data, so don't add decoration that looks like weather.

- `Terrain` maps hours to positions and colours. `TerrainCache` shares one between the painters.
- `painters.dart` has one painter per layer, each in its own `RepaintBoundary`, so that only the falling rain repaints every frame and only the overhead sky, orb and marker follow a drag.
- `sky_light.dart` picks sky colours from the sun's height and the cloud cover. The `top` colours sit behind white text and must keep a contrast of at least 4.5:1.
- `_Steady` reserves space for the longest text of any hour, so that the scene doesn't jump during a drag.
- `QuietScene` is the backdrop when there is no weather to draw.

## UI conventions

- Colours, the theme and the `mona()` text style are in `lib/ui/theme.dart`. Mona Sans is a variable font, so set weight and width through `mona()`; `fontWeight` alone isn't enough.
- Text over the sky and ground is left-aligned, 28 px from the edge.
- Put times and weather into words with `Words`, which follows the device's 12- or 24-hour clock.
- Weather icons are drawn from the logo's shapes in `shapes.dart`, not taken from an icon set or emoji.
- Continuous motion must stop when `prefersStillness` (`theme.dart`) is true. `MediaQuery.disableAnimationsOf` alone misses iOS's Reduce Motion.

## Platform notes

- Only Android and iOS (15 or newer) are supported targets. iOS plugins use Swift Package Manager, so CocoaPods is not needed. The other platform folders are unconfigured `flutter create` output.
- The Gradle, AGP and Kotlin versions are the ones Flutter 3.50 uses for new projects, and it refuses to build with an Android Gradle Plugin older than 9.1.1. Builds need Java 17 or newer.
- `docs` holds the README's screenshots and its video, as `demo.webp` (plays in the README) and `demo.mp4`. Retake them when the design changes.
- The app ID is `tech.zephyro.nimbus` on Android and iOS. Android release builds are still signed with the debug key.
