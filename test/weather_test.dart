import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/models/sky.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/services/load_failure.dart';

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
      // At sea, for example.
      fakes.weather =
          (_) async =>
              http.Response(jsonEncode({...weatherJson(), 'name': ''}), 200);
      expect((await loadWeather()).city, 'Your location');
    }),
  );

  test(
    'what is measured now replaces the forecast for this hour',
    () => fakes.run(() async {
      final weather = await loadWeather();
      expect(weather.hours, hasLength(25));
      expect(weather.now.time, DateTime.utc(2026, 12, 24, 15));
      expect(weather.now.temperature, 17);
      expect(weather.now.label, 'Broken clouds');
      expect(weather.hours[1].temperature, 16.1);
      expect(weather.windSpeed, closeTo(11.5, 0.1));
    }),
  );

  test(
    "today's range includes the current temperature",
    () => fakes.run(() async {
      Future<(double, double)> range() async {
        final today = (await loadWeather()).days.first;
        return (today.tMin, today.tMax);
      }

      expect(await range(), (9.2, 18.2));
      fakes.weather =
          (_) async =>
              http.Response(jsonEncode(weatherJson(temperature: 20)), 200);
      expect(await range(), (9.2, 20));
    }),
  );

  test(
    'the forecast is optional',
    () => fakes.run(() async {
      for (final reply in <Reply>[
        (_) async => throw http.ClientException('offline'),
        (_) async => http.Response('{}', 500),
        (_) async => http.Response('{"daily":{}}', 200),
      ]) {
        fakes.forecast = reply;
        final weather = await loadWeather();
        expect(weather.hasForecast, false);
        expect(weather.now.temperature, 17);
      }
    }),
  );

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
    'a failed refresh keeps what another refresh loaded meanwhile',
    () => fakes.run(() async {
      final bloc = WeatherBloc();
      await load(bloc);
      final slow = Completer<http.Response>();
      fakes.weather = (_) => slow.future;
      bloc.add(FetchWeather());
      await pumpEventQueue();
      fakes.weather =
          (_) async =>
              http.Response(jsonEncode(weatherJson(temperature: 21)), 200);
      await load(bloc);
      slow.completeError(http.ClientException(''));
      await pumpEventQueue();
      final state = bloc.state as WeatherSuccess;
      expect(state.refreshFailure, LoadFailure.connection);
      expect(state.weather.now.temperature, 21);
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

  test('draws every OpenWeatherMap condition', () {
    for (final (id, sky) in [
      (201, Sky.thunder),
      (301, Sky.rain),
      (511, Sky.rain),
      (616, Sky.snow),
      (741, Sky.fog),
      (781, Sky.cloudy),
      (800, Sky.clear),
      (802, Sky.partlyCloudy),
      (804, Sky.cloudy),
    ]) {
      expect(Sky.fromOpenWeather(id), sky);
    }
  });
}
