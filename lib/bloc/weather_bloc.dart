import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nimbus/models/weather.dart';
import 'package:equatable/equatable.dart';
import 'package:nimbus/services/load_failure.dart';
import 'package:nimbus/services/weather_service.dart';
import 'package:nimbus/services/location_service.dart';
import 'package:geolocator/geolocator.dart';

part 'weather_event.dart';
part 'weather_state.dart';

class WeatherBloc extends Bloc<WeatherEvent, WeatherState> {
  final WeatherService weatherService = WeatherService();

  WeatherBloc() : super(WeatherInitial()) {
    on<FetchWeather>((event, emit) async {
      final previous = state;
      if (previous is WeatherSuccess) {
        emit(WeatherSuccess(previous.weather, isRefreshing: true));
      } else {
        emit(WeatherLoading());
      }
      try {
        final Position position = await LocationService.getCurrentLocation();
        final Weather weather = await weatherService.fetchWeather(position);
        emit(WeatherSuccess(weather));
      } catch (e, stackTrace) {
        addError(e, stackTrace);
        final failure = LoadFailure.from(e);
        // Not `previous`: another refresh may have succeeded meanwhile.
        final current = state;
        emit(
          current is WeatherSuccess
              ? WeatherSuccess(current.weather, refreshFailure: failure)
              : WeatherFailure(failure),
        );
      }
    });
  }
}
