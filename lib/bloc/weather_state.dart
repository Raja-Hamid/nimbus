part of 'weather_bloc.dart';

sealed class WeatherState extends Equatable {
  const WeatherState();

  @override
  List<Object?> get props => [];
}

class WeatherInitial extends WeatherState {}

class WeatherLoading extends WeatherState {}

class WeatherSuccess extends WeatherState {
  final Weather weather;
  final String condition;
  final bool isRefreshing;

  /// Set when the latest refresh failed and [weather] is from an earlier one.
  final LoadFailure? refreshFailure;

  const WeatherSuccess(
    this.weather,
    this.condition, {
    this.isRefreshing = false,
    this.refreshFailure,
  });

  @override
  List<Object?> get props => [weather, condition, isRefreshing, refreshFailure];
}

class WeatherFailure extends WeatherState {
  final LoadFailure failure;

  const WeatherFailure(this.failure);

  @override
  List<Object?> get props => [failure];
}
