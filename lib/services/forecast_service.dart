import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/models/forecast.dart';

class ForecastService {
  static Future<List<Forecast>> fetchForecast(Position position) async {
    final daily = await _fetchDaily(
      position,
      fields: Forecast.apiFields,
      days: 7,
      timeout: const Duration(seconds: 15),
    );
    final forecast = Forecast.listFromJson(daily);
    if (forecast.isEmpty) throw Exception('Forecast response has no days');
    return forecast;
  }

  static Future<({double min, double max})> fetchTodayRange(
    Position position,
  ) async {
    final daily = await _fetchDaily(
      position,
      fields: const ['temperature_2m_min', 'temperature_2m_max'],
      days: 1,
      timeout: const Duration(seconds: 5),
    );
    return (
      min: (daily['temperature_2m_min'][0] as num).toDouble(),
      max: (daily['temperature_2m_max'][0] as num).toDouble(),
    );
  }

  static Future<Map<String, dynamic>> _fetchDaily(
    Position position, {
    required List<String> fields,
    required int days,
    required Duration timeout,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${position.latitude}',
      'longitude': '${position.longitude}',
      'daily': fields.join(','),
      'timezone': 'auto',
      'forecast_days': '$days',
    });
    final response = await http.get(uri).timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('Forecast request failed: ${response.statusCode}');
    }
    return jsonDecode(response.body)['daily'];
  }
}
