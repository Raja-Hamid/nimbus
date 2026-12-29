import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding_platform_interface/geocoding_platform_interface.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/ui/screens/weather_screen.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class FakeGeolocator extends GeolocatorPlatform
    with MockPlatformInterfaceMixin {
  bool locationOn = true;
  LocationPermission permission = LocationPermission.whileInUse;
  double latitude = 33.6;
  Object? error;

  /// Age of the last known position; null for none.
  Duration? lastKnownAge;
  bool answersPermissionRequest = true;
  int settingsOpened = 0;
  LocationSettings? lastSettings;

  @override
  Future<bool> isLocationServiceEnabled() async => locationOn;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() =>
      answersPermissionRequest
          ? Future.value(permission)
          : Completer<LocationPermission>().future;

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    lastSettings = locationSettings;
    if (error != null) throw error!;
    return position();
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => lastKnownAge == null ? null : position(age: lastKnownAge!);

  Position position({Duration age = Duration.zero}) {
    return Position(
      latitude: latitude,
      longitude: 73,
      timestamp: DateTime.now().subtract(age),
      accuracy: 1,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

class FakeGeocoding extends GeocodingPlatform with MockPlatformInterfaceMixin {
  Future<List<Placemark>> Function() reply =
      () async => [const Placemark(locality: 'Islamabad')];

  @override
  Future<List<Placemark>> placemarkFromCoordinates(double lat, double lon) =>
      reply();
}

class FakeUrlLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  final opened = <String>[];
  bool hasBrowser = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    if (!hasBrowser) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    opened.add(url);
    return true;
  }
}

typedef Reply = Future<http.Response> Function(http.Request request);

/// Fake platform and network, all succeeding until a test changes them.
class Fakes {
  final location = FakeGeolocator();
  final geocoding = FakeGeocoding();
  final links = FakeUrlLauncher();
  final requests = <http.Request>[];
  Reply weather = (_) async => http.Response(jsonEncode(weatherJson()), 200);
  Reply forecast = (_) async => http.Response(jsonEncode(outlookJson()), 200);

  Fakes() {
    GeolocatorPlatform.instance = location;
    GeocodingPlatform.instance = geocoding;
    UrlLauncherPlatform.instance = links;
  }

  Iterable<http.Request> sentTo(String host) =>
      requests.where((request) => request.url.host == host);

  Future<void> run(Future<void> Function() body) => http.runWithClient(
    body,
    () => MockClient((request) {
      requests.add(request);
      return request.url.host == openMeteo
          ? forecast(request)
          : weather(request);
    }),
  );
}

const openWeather = 'api.openweathermap.org';
const openMeteo = 'api.open-meteo.com';

/// Now, for the app: a cloudy afternoon, on the clock of the place.
final _now = DateTime.utc(2026, 12, 24, 15);

/// Five and a half hours ahead of UTC, which is unlikely to be the time zone of
/// the computer that runs the tests.
const _offset = Duration(hours: 5, minutes: 30);

int _unixTime(DateTime time) =>
    time.subtract(_offset).millisecondsSinceEpoch ~/ 1000;

Map<String, dynamic> weatherJson({
  int id = 803,
  String description = 'broken clouds',
  String icon = '04d',
  num temperature = 17,
  int clouds = 75,
}) => {
  'dt': _unixTime(_now),
  'timezone': _offset.inSeconds,
  'name': 'Station',
  'sys': {
    'sunrise': _unixTime(DateTime.utc(2026, 12, 24, 7, 10)),
    'sunset': _unixTime(DateTime.utc(2026, 12, 24, 17, 5)),
  },
  'main': {
    'temp': temperature,
    'feels_like': temperature - 1.6,
    'humidity': 64,
  },
  'wind': {'speed': 3.2, 'deg': 315},
  'clouds': {'all': clouds},
  'weather': [
    {'id': id, 'description': description, 'icon': icon},
  ],
};

Map<String, dynamic> outlookJson({Map<String, dynamic>? hourly}) => {
  'hourly': hourly ?? hourlyJson(),
  'daily': dailyJson(),
};

/// The next 24 hours: rain in the evening and a cold, clear morning.
Map<String, dynamic> hourlyJson({
  List<num> temperatures = const [
    16.8, 16.1, 14.9, 13.2, 12.4, 11.8, 11.3, 10.9, 10.4, 9.8, 9.1, 8.3, 7.6, //
    7.0, 6.6, 6.3, 7.9, 10.2, 12.6, 14.3, 15.7, 16.4, 16.9, 16.6, 15.8,
  ],
  List<int> codes = const [
    3, 3, 3, 61, 63, 63, 61, 51, 3, 2, 2, 1, 0, //
    0, 0, 0, 0, 1, 2, 2, 2, 2, 3, 3, 3,
  ],
  List<int?> chances = const [
    10, 15, 25, 62, 81, 78, 55, 40, 20, 8, 5, 0, 0, //
    0, 0, 0, 0, 0, 3, 5, 5, 5, 8, 10, 10,
  ],
  List<int> clouds = const [
    75, 80, 90, 100, 100, 100, 100, 90, 70, 45, 30, 15, 5, //
    0, 0, 0, 5, 15, 30, 35, 40, 45, 60, 65, 70,
  ],
}) => {
  'time': [
    for (var i = 0; i < 25; i++)
      _now.add(Duration(hours: i)).toIso8601String().substring(0, 16),
  ],
  'temperature_2m': temperatures,
  'apparent_temperature': [for (final t in temperatures) t - 1.8],
  'precipitation_probability': chances,
  'precipitation': [
    for (final code in codes) code >= 95 ? 4.0 : (code >= 51 ? 1.6 : 0.0),
  ],
  'weather_code': codes,
  'cloud_cover': clouds,
  'is_day': [
    for (var i = 0; i < 25; i++)
      (15 + i) % 24 >= 7 && (15 + i) % 24 < 17 ? 1 : 0,
  ],
};

/// Seven days with long values, to stress the layout.
Map<String, dynamic> dailyJson() => {
  'time': [for (var day = 24; day <= 30; day++) '2026-12-$day'],
  'weather_code': [51, 96, 61, 0, 3, 45, 85],
  'temperature_2m_min': [9.2, 12.4, 7.0, 4.3, -27.6, 7.4, 4.6],
  'temperature_2m_max': [18.2, 13.9, 12.6, 8.2, -10.0, 12.0, 9.3],
  'precipitation_sum': [0.1, 120.2, 7.4, 0.1, 0.0, 0.6, 0.6],
  'precipitation_probability_max': [2, 100, 78, 69, null, 26, 16],
  'wind_speed_10m_max': [18.7, 116.6, 26.2, 15.1, 15.5, 20.9, 15.8],
  'sunrise': [for (var day = 24; day <= 30; day++) '2026-12-${day}T07:10'],
  'sunset': [for (var day = 24; day <= 30; day++) '2026-12-${day}T17:05'],
  'uv_index_max': [3.4, 2.7, 1.2, 3.5, 3.6, 3.1, 0.9],
};

/// The default test font is far wider than the real one.
Future<void> loadFonts() async {
  final font = FontLoader('Mona Sans')..addFont(
    File('assets/fonts/MonaSans.ttf').readAsBytes().then(ByteData.sublistView),
  );
  await font.load();
}

void setScreen(
  WidgetTester tester, {
  Size size = const Size(412, 915),
  double textScale = 1,
  double navigationBar = 48,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(top: 24, bottom: navigationBar);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

Widget app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: nimbusTheme,
  home: home,
);

Widget weatherScreen({Duration staleAfter = const Duration(minutes: 20)}) =>
    BlocProvider(
      create: (_) => WeatherBloc()..add(FetchWeather()),
      child: WeatherScreen(staleAfter: staleAfter),
    );

/// Animations never stop here, so `pumpAndSettle` would time out.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Removes the screen and lets its timers run out.
Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}
