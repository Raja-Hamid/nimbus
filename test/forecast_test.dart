import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/services/forecast_service.dart';

import 'support.dart';

void main() {
  late Fakes fakes;
  setUp(() => fakes = Fakes());

  Future<List<Forecast>> fetch() async =>
      ForecastService.fetchForecast(await fakes.location.getCurrentPosition());

  test(
    'requests and reads seven days',
    () => fakes.run(() async {
      final forecast = await fetch();
      final url = fakes.requests.single.url;
      expect(url.scheme, 'https');
      expect(url.queryParameters['daily'], Forecast.apiFields.join(','));
      expect(url.queryParameters['forecast_days'], '7');
      expect(url.queryParameters['timezone'], 'auto');

      expect(forecast, hasLength(7));
      expect(forecast[2].day, DateTime(2026, 12, 26));
      expect(forecast[2].conditionLabel, 'Light rain');
      expect(forecast[2].precipitationChance, 78);
      expect(forecast[4].precipitationChance, null);
      expect(forecast[6].tAvg, 7.0);
    }),
  );

  test('leaves out days with missing values', () {
    final daily = dailyJson();
    daily['temperature_2m_max'] = [18.2, 13.9, 12.6, null, -10.0, 12.0, 9.3];
    final days = Forecast.listFromJson(daily).map((f) => f.day.day);
    expect(days, [24, 25, 26, 28, 29, 30]);
  });

  test(
    'throws on errors and empty responses',
    () => fakes.run(() async {
      fakes.forecast = (_) async => http.Response('{"error":true}', 429);
      await expectLater(fetch(), throwsException);
      fakes.forecast = (_) async => http.Response('{"daily":{"time":[]}}', 200);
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
