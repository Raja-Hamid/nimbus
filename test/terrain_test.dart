import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/landscape/sky_light.dart';
import 'package:nimbus/ui/landscape/terrain.dart';

import 'support.dart';

void main() {
  late Fakes fakes;
  setUp(() => fakes = Fakes());

  Future<Weather> load() async {
    final bloc = WeatherBloc()..add(FetchWeather());
    final state = await bloc.stream.firstWhere((s) => s is! WeatherLoading);
    return (state as WeatherSuccess).weather;
  }

  void useDaily(Map<String, dynamic> changes) =>
      fakes.forecast =
          (_) async => http.Response(
            jsonEncode({
              'hourly': hourlyJson(),
              'daily': {...dailyJson(), ...changes},
            }),
            200,
          );

  test(
    'the ridge is higher where it is warmer',
    () => fakes.run(() async {
      // Far from the forecast, which must not show as a cliff.
      fakes.weather =
          (_) async =>
              http.Response(jsonEncode(weatherJson(temperature: 30)), 200);
      final weather = await load();
      final terrain = Terrain(weather, const Size(400, 800));
      double ridge(int hour) => terrain.ridgeAt(terrain.xOf(hour * 1.0), 1);

      expect(weather.now.temperature, 30);
      // 16.8°, 16.1°, 6.3° and 16.9°, and up is towards zero.
      expect(ridge(0), lessThan(ridge(1)));
      expect(ridge(1), lessThan(ridge(15)));
      expect(ridge(22), lessThan(ridge(0)));
      for (var hour = 0; hour < 25; hour++) {
        expect(terrain.hourAt(terrain.xOf(hour * 1.0)), closeTo(hour, 0.001));
        expect(
          ridge(hour),
          inInclusiveRange(
            terrain.landTop,
            terrain.size.height - Terrain.lowestGround,
          ),
        );
      }
    }),
  );

  test(
    'the sun is up by day and down by night',
    () => fakes.run(() async {
      final path = SunPath(await load());
      double height(int day, int hour, [int minute = 0]) =>
          path.heightAt(DateTime.utc(2026, 12, day, hour, minute), isDay: true);
      expect(height(24, 12), greaterThan(0.9));
      expect(height(24, 17, 5), closeTo(0, 0.01));
      expect(height(25, 0), lessThan(-0.9));
      expect(height(25, 7, 10), closeTo(0, 0.01));
      expect(height(25, 12), greaterThan(0.9));
    }),
  );

  test(
    'the sun stays up or down around polar days and nights',
    () => fakes.run(() async {
      const none = '1970-01-01T00:00';
      final sunrise = dailyJson()['sunrise'] as List;
      final sunset = dailyJson()['sunset'] as List;
      for (final (first, last) in [(0, 3), (3, 7)]) {
        // Only the days from `first` up to `last` have a sunrise.
        useDaily({
          for (final (key, times) in [('sunrise', sunrise), ('sunset', sunset)])
            key: [
              for (var i = 0; i < 7; i++)
                i >= first && i < last ? times[i] : none,
            ],
        });
        final path = SunPath(await load());
        final without = DateTime.utc(2026, 12, first == 0 ? 29 : 24, 12);
        expect(path.heightAt(without, isDay: true), greaterThan(0.3));
        expect(path.heightAt(without, isDay: false), lessThan(-0.3));
      }
    }),
  );

  test(
    'the sun can set after midnight',
    () => fakes.run(() async {
      useDaily({
        'sunrise': [
          for (var day = 24; day <= 30; day++) '2026-12-${day}T02:57',
        ],
        'sunset': [for (var day = 25; day <= 31; day++) '2026-12-${day}T00:47'],
      });
      final path = SunPath(await load());
      for (final day in [24, 25]) {
        final time = DateTime.utc(2026, 12, day, 0, 20);
        expect(path.heightAt(time, isDay: true), closeTo(0.06, 0.02));
      }
    }),
  );

  test('white text is readable on every sky', () {
    for (var height = -1.0; height <= 1; height += 0.05) {
      for (var gloom = 0.0; gloom <= 1; gloom += 0.1) {
        final sky = skyColors(height, gloom).top.computeLuminance();
        expect(1.05 / (sky + 0.05), greaterThan(4.5));
      }
    }
  });
}
