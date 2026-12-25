import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding_platform_interface/geocoding_platform_interface.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nimbus/bloc/forecast_bloc.dart';
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/ui/screens/forecast_screen.dart';
import 'package:nimbus/ui/screens/weather_screen.dart';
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
  Reply forecast =
      (_) async => http.Response(jsonEncode({'daily': dailyJson()}), 200);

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

Map<String, dynamic> weatherJson({
  int id = 803,
  String description = 'broken clouds',
  String icon = '04d',
}) => {
  'dt': 1766570000,
  'name': 'Station',
  'sys': {'sunrise': 1766540000, 'sunset': 1766580000},
  'main': {'temp': 17, 'temp_max': 17, 'temp_min': 17},
  'weather': [
    {'id': id, 'description': description, 'icon': icon},
  ],
};

/// Seven days with long values, to stress the layout.
Map<String, dynamic> dailyJson() => {
  'time': [for (var day = 24; day <= 30; day++) '2026-12-$day'],
  'weather_code': [51, 96, 61, 0, 3, 57, 85],
  'temperature_2m_mean': [11.7, 12.9, 11.4, 6.0, -19.1, 9.3, 7],
  'temperature_2m_min': [9.2, 12.4, 7.0, 4.3, -27.6, 7.4, 4.6],
  'temperature_2m_max': [18.2, 13.9, 12.6, 8.2, -10.0, 12.0, 9.3],
  'precipitation_sum': [0.1, 120.2, 7.4, 0.1, 0.0, 0.6, 0.6],
  'precipitation_probability_max': [2, 100, 78, 69, null, 26, 16],
  'wind_speed_10m_max': [18.7, 116.6, 26.2, 15.1, 15.5, 20.9, 15.8],
};

/// The default test font is far wider than the real one.
Future<void> loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());

  final roboto = FontLoader('Roboto');
  for (final weight in ['Light', 'Regular', 'Medium', 'Bold']) {
    roboto.addFont(read('$dir/Roboto-$weight.ttf'));
  }
  await roboto.load();
  final greeting = FontLoader('SAN FRANCISCO')
    ..addFont(read('assets/fonts/SueEllenFrancisco-Regular.ttf'));
  await greeting.load();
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

Widget app(Widget home) => ScreenUtilInit(
  designSize: const Size(412, 915),
  builder: (_, _) => MaterialApp(home: home),
);

Widget weatherScreen() => BlocProvider(
  create: (_) => WeatherBloc()..add(FetchWeather()),
  child: const WeatherScreen(),
);

Widget forecastScreen() => BlocProvider(
  create:
      (_) => ForecastBloc(FakeGeolocator().position())..add(FetchForecast()),
  child: const ForecastScreen(),
);

/// Animations never stop here, so `pumpAndSettle` would time out.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Removes the screen and lets its clock timer run out.
Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 6));
}
