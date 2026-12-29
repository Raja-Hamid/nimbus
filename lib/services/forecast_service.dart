import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/weather.dart';

class ForecastService {
  /// Loads the next 24 hours and seven days.
  static Future<Outlook> fetchOutlook(Position position) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${position.latitude}',
      'longitude': '${position.longitude}',
      'hourly': Hour.apiFields.join(','),
      'daily': Forecast.apiFields.join(','),
      'timezone': 'auto',
      'forecast_hours': '25',
      'forecast_days': '7',
    });
    // The current weather waits for this, so don't hold it up for long.
    final response = await http.get(uri).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      throw Exception('Forecast request failed: ${response.statusCode}');
    }
    final json = jsonDecode(response.body);
    return (
      hours: Hour.listFromJson(json['hourly']),
      days: Forecast.listFromJson(json['daily']),
    );
  }
}
