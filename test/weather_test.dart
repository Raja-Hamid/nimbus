import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/services/load_failure.dart';
import 'package:nimbus/services/weather_service.dart';

import 'support.dart';

Future<WeatherState> load(WeatherBloc bloc) {
  final result = bloc.stream.firstWhere(
    (state) =>
        state is WeatherFailure ||
        (state is WeatherSuccess && !state.isRefreshing),
  );
  bloc.add(FetchWeather());
  return result;
}

Future<Weather> loadWeather() async =>
    (await load(WeatherBloc()) as WeatherSuccess).weather;

Future<LoadFailure> loadFailure() async =>
    (await load(WeatherBloc()) as WeatherFailure).failure;

void main() {
  late Fakes fakes;
  setUp(() => fakes = Fakes());

  test(
    'looks up weather by coordinates',
    () => fakes.run(() async {
      final weather = await loadWeather();
      final query = fakes.sentTo(openWeather).single.url.queryParameters;
      expect(query, containsPair('lat', '33.6'));
      expect(query, containsPair('lon', '73.0'));
      expect(query, containsPair('units', 'metric'));
      expect(weather.city, 'Islamabad');
    }),
  );

  test(
    'falls back to the API place name',
    () => fakes.run(() async {
      fakes.geocoding.reply = () async => [const Placemark(locality: '')];
      expect((await loadWeather()).city, 'Station');
      fakes.geocoding.reply = () async => [];
      expect((await loadWeather()).city, 'Station');
      fakes.geocoding.reply = () async => throw Exception();
      expect((await loadWeather()).city, 'Station');
    }),
  );

  group('temperature range', () {
    test(
      'comes from the daily forecast',
      () => fakes.run(() async {
        final weather = await loadWeather();
        expect((weather.tempMin, weather.tempMax), (9.2, 18.2));
      }),
    );

    test(
      'always includes the current temperature',
      () => fakes.run(() async {
        fakes.forecast =
            (_) async => http.Response(
              '{"daily":{"temperature_2m_min":[9],"temperature_2m_max":[16]}}',
              200,
            );
        expect((await loadWeather()).tempMax, 17);
      }),
    );

    test(
      'is optional',
      () => fakes.run(() async {
        for (final reply in <Reply>[
          (_) async => throw http.ClientException('offline'),
          (_) async => http.Response('{}', 500),
          (_) async => http.Response('{"daily":{}}', 200),
        ]) {
          fakes.forecast = reply;
          final weather = await loadWeather();
          expect((weather.tempMin, weather.tempMax), (null, null));
        }
      }),
    );
  });

  test(
    'refreshing uses the new location',
    () => fakes.run(() async {
      final bloc = WeatherBloc();
      await load(bloc);
      fakes.location.latitude = 24.8;
      final state = await load(bloc) as WeatherSuccess;
      expect(fakes.sentTo(openWeather).last.url.queryParameters['lat'], '24.8');
      expect(state.weather.position.latitude, 24.8);
    }),
  );

  test(
    'a slow location falls back to a recent one',
    () => fakes.run(() async {
      fakes.location.error = TimeoutException('');
      fakes.location.lastKnownAge = const Duration(hours: 1);
      expect((await loadWeather()).position.latitude, 33.6);
      fakes.location.lastKnownAge = const Duration(hours: 5);
      expect(await loadFailure(), LoadFailure.timeout);
    }),
  );

  testWidgets('an unanswered permission request times out', (tester) async {
    fakes.location.permission = LocationPermission.denied;
    fakes.location.answersPermissionRequest = false;
    final bloc = WeatherBloc()..add(FetchWeather());
    await tester.pump(const Duration(seconds: 59));
    expect(bloc.state, isA<WeatherLoading>());
    await tester.pump(const Duration(seconds: 2));
    expect((bloc.state as WeatherFailure).failure, LoadFailure.timeout);
  });

  test(
    'accepts days without sunrise or sunset',
    () => fakes.run(() async {
      for (final sys in [
        {},
        {'sunrise': 0, 'sunset': 0},
      ]) {
        fakes.weather =
            (_) async =>
                http.Response(jsonEncode(weatherJson()..['sys'] = sys), 200);
        final weather = await loadWeather();
        expect((weather.sunrise, weather.sunset), (null, null));
      }
    }),
  );

  test(
    'allows more time when location is off',
    () => fakes.run(() async {
      await loadWeather();
      expect(
        fakes.location.lastSettings!.timeLimit,
        const Duration(seconds: 20),
      );
      fakes.location.locationOn = false;
      await loadWeather();
      expect(
        fakes.location.lastSettings!.timeLimit,
        const Duration(seconds: 60),
      );
    }),
  );

  test(
    'classifies location failures',
    () => fakes.run(() async {
      final location = fakes.location;
      location.permission = LocationPermission.denied;
      expect(await loadFailure(), LoadFailure.permissionDenied);
      location.permission = LocationPermission.deniedForever;
      expect(await loadFailure(), LoadFailure.permissionDeniedForever);
      location.locationOn = false;
      expect(await loadFailure(), LoadFailure.locationOff);

      location.permission = LocationPermission.whileInUse;
      location.error = const LocationServiceDisabledException();
      expect(await loadFailure(), LoadFailure.locationOff);
      location.error = TimeoutException('');
      expect(await loadFailure(), LoadFailure.timeout);
    }),
  );

  test(
    'classifies network failures',
    () => fakes.run(() async {
      fakes.weather = (_) async => throw http.ClientException('');
      expect(await loadFailure(), LoadFailure.connection);
      fakes.weather = (_) async => throw const SocketException('');
      expect(await loadFailure(), LoadFailure.connection);
      fakes.weather = (_) async => http.Response('{}', 401);
      expect(await loadFailure(), LoadFailure.unknown);
    }),
  );

  test(
    'a failed refresh keeps the weather',
    () => fakes.run(() async {
      final bloc = WeatherBloc();
      await load(bloc);
      final working = fakes.weather;
      fakes.weather = (_) async => throw http.ClientException('');
      for (var i = 0; i < 2; i++) {
        final state = await load(bloc) as WeatherSuccess;
        expect(state.refreshFailure, LoadFailure.connection);
        expect(state.weather.city, 'Islamabad');
      }
      fakes.weather = working;
      expect((await load(bloc) as WeatherSuccess).refreshFailure, null);
    }),
  );

  test('picks an existing animation for every condition', () {
    for (final (id, day, dark) in [
      (201, 'thunderstorm', 'thunderstorm'),
      (301, 'day_drizzle', 'night_drizzle'),
      (500, 'day_rain', 'night_rain'),
      (511, 'day_rain', 'night_rain'),
      (616, 'snow', 'snow'),
      (741, 'atmosphere', 'atmosphere'),
      (800, 'day_clear', 'night_clear'),
      (804, 'day_clouds', 'night_clouds'),
    ]) {
      String asset(String icon) => WeatherService().getWeatherCondition(
        Weather.fromJson(
          weatherJson(id: id, icon: icon),
          position: fakes.location.position(),
        ),
      );
      expect(asset('01d'), 'assets/lotties/$day.json');
      expect(asset('01n'), 'assets/lotties/$dark.json');
      expect(File('assets/lotties/$day.json').existsSync(), true);
      expect(File('assets/lotties/$dark.json').existsSync(), true);
    }
  });
}
