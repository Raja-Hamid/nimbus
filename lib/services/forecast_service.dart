import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/models/forecast.dart';

class ForecastService {
  static Future<List<Forecast>> fetchForecast(Position position) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${position.latitude}',
      'longitude': '${position.longitude}',
      'daily': Forecast.apiFields.join(','),
      'timezone': 'auto',
      'forecast_days': '7',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Forecast request failed: ${response.statusCode}');
    }
    final forecast = Forecast.listFromJson(jsonDecode(response.body)['daily']);
    if (forecast.isEmpty) throw Exception('Forecast response has no days');
    return forecast;
  }
}
