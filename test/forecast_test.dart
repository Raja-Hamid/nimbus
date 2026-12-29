import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/services/forecast_service.dart';

import 'support.dart';

void main() {
  late Fakes fakes;
  setUp(() => fakes = Fakes());

  Future<Outlook> fetch() async =>
      ForecastService.fetchOutlook(await fakes.location.getCurrentPosition());

  test(
    'requests and reads 24 hours and seven days',
    () => fakes.run(() async {
      final (:hours, days: forecast) = await fetch();
      final url = fakes.requests.single.url;
      expect(url.scheme, 'https');
      expect(url.queryParameters['daily'], Forecast.apiFields.join(','));
      expect(url.queryParameters['hourly'], Hour.apiFields.join(','));
      expect(url.queryParameters['forecast_hours'], '25');
      expect(url.queryParameters['forecast_days'], '7');
      expect(url.queryParameters['timezone'], 'auto');

      expect(forecast, hasLength(7));
      expect(forecast[2].day, DateTime.utc(2026, 12, 26));
      expect(forecast[2].conditionLabel, 'Light rain');
      expect(forecast[2].precipitationChance, 78);
      expect(forecast[4].precipitationChance, null);
      expect(forecast[6].sunrise, DateTime.utc(2026, 12, 30, 7, 10));

      expect(hours, hasLength(25));
      expect(hours[4].time, DateTime.utc(2026, 12, 24, 19));
      expect(hours[4].sky, Sky.rain);
      expect(hours[4].cloudCover, 1);
      expect(hours[4].isDay, false);
    }),
  );

  test('leaves out days with missing values', () {
    final daily = dailyJson();
    daily['temperature_2m_max'] = [18.2, 13.9, 12.6, null, -10.0, 12.0, 9.3];
    final days = Forecast.listFromJson(daily).map((f) => f.day.day);
    expect(days, [24, 25, 26, 28, 29, 30]);
  });

  test('stops the hours at a gap', () {
    final hourly = hourlyJson();
    hourly['temperature_2m'] = [
      for (var i = 0; i < 25; i++) i == 9 ? null : 10,
    ];
    expect(Hour.listFromJson(hourly), hasLength(9));
  });

  test('has no sun times for polar days and nights', () {
    final daily = dailyJson();
    daily['sunrise'][0] = '2026-12-24T00:00';
    daily['sunset'][0] = '2026-12-25T00:00';
    daily['sunrise'][1] = daily['sunset'][1] = '1970-01-01T00:00';
    final days = Forecast.listFromJson(daily);
    expect((days[0].sunrise, days[0].sunset), (null, null));
    expect((days[1].sunrise, days[1].sunset), (null, null));
    expect(days[2].sunrise, isNotNull);
  });

  test(
    'throws on errors',
    () => fakes.run(() async {
      fakes.forecast = (_) async => http.Response('{"error":true}', 429);
      await expectLater(fetch(), throwsException);
    }),
  );

  test('labels every weather code Open-Meteo documents', () {
    const codes = [
      0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, //
      71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 97, 99,
    ];
    for (final code in codes) {
      final daily = dailyJson();
      daily['weather_code'] = List.filled(7, code);
      final label = Forecast.listFromJson(daily).first.conditionLabel;
      expect(label, isNot('Unknown'), reason: 'code $code');
    }
  });
}
