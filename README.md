# Nimbus

A weather app for Android and iOS that draws the next 24 hours as a landscape. The hills are the temperature, the sky runs from now into tomorrow, and rain and snow fall where they are forecast.

<p align="center">
  <img src="docs/demo.webp" width="300" alt="Dragging along the landscape through the next 24 hours in Edinburgh, from a cloudy afternoon through a rainy night to snow, then opening Wednesday in the week below">
</p>
<p align="center"><a href="docs/demo.mp4">Watch the video in higher quality</a></p>

| Now | Drag to another hour | Below freezing | The week |
| --- | --- | --- | --- |
| <img src="docs/screenshots/now.png" width="200" alt="Edinburgh on a rainy afternoon: the current temperature above hills, with rain through the night and snow the next day"> | <img src="docs/screenshots/later.png" width="200" alt="The same landscape with the marker dragged to the night, and the sky, temperature and description changed to match"> | <img src="docs/screenshots/snow.png" width="200" alt="Sapporo on a winter night: hills covered in white because every hour is below freezing"> | <img src="docs/screenshots/week.png" width="200" alt="The seven-day forecast with temperature ranges, above today's sunrise, sunset, wind, humidity and UV index"> |

## Reading the landscape

- **Left to right is time**, from now to this time tomorrow.
- **The ridge is the temperature.** Its warmest and coldest hours are labelled, and it turns white below 0°.
- **Clouds, rain, snow, fog and lightning** appear above the hours they are forecast for.
- **The marker is the hour you are looking at.** Drag or tap to move it. The temperature, description, sky colour, and sun or moon follow.

## Features

- The current weather where you are, and one line on what is coming, such as "Rain expected around 6 PM"
- Seven days on one temperature scale; tap a day for rain or snow, wind and UV
- Sunrise, sunset, wind, humidity and UV index today
- Pull down to refresh, which also updates your location
- Keeps showing the last weather when a refresh fails, and the current weather when only the forecast is missing
- Supports screen readers, large text, reduced motion and the 24-hour clock

## Getting started

You need:

- [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer
- For Android, Java 17 or newer
- For iOS, a Mac with Xcode; the app runs on iOS 15 or newer
- A free [OpenWeatherMap API key](https://openweathermap.org/api)

1. Clone the project:

   ```sh
   git clone https://github.com/Raja-Hamid/nimbus.git
   cd nimbus
   ```

2. Create `lib/constants/keys.dart`. Git ignores it, so your key isn't committed:

   ```dart
   const apiKey = 'your OpenWeatherMap key';
   ```

3. Run the app:

   ```sh
   flutter pub get
   flutter run
   ```

The app needs location permission. On an emulator or simulator, set a location first.

A new key can take up to two hours to start working. Until then, the app says "The weather didn't load".

## Tests

```sh
flutter test
```

The tests use fake location and network data, but `keys.dart` must exist for the app to compile. Any value works.

## How it is built

| Folder | Contents |
| --- | --- |
| `lib/bloc` | Loading and refreshing, with [flutter_bloc](https://pub.dev/packages/flutter_bloc) |
| `lib/models` | The weather, its hours and its days |
| `lib/services` | Location, both weather services, and what to tell people when something fails |
| `lib/ui/landscape` | The landscape, drawn with `CustomPainter` |
| `lib/ui/widgets` | The week, today's conditions and error messages |

The artwork is drawn in code, so there are no image or animation files.

## Data and credits

- Current weather: [OpenWeather](https://openweathermap.org/), which requires a visible credit in the app.
- Hourly and daily forecast: [Open-Meteo](https://open-meteo.com/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Its free API is for non-commercial use only, so an app with ads or subscriptions needs a paid plan.
- Typeface: [Mona Sans](https://github.com/github/mona-sans), under the [SIL Open Font License](assets/fonts/MonaSans-OFL.txt).
