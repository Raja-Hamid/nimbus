import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/ui/landscape/quiet_scene.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/widgets/load_error_view.dart';
import 'package:nimbus/ui/widgets/weather_view.dart';

class WeatherScreen extends StatefulWidget {
  /// How old the weather may be when someone returns to the app.
  final Duration staleAfter;

  const WeatherScreen({
    super.key,
    this.staleAfter = const Duration(minutes: 20),
  });

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refreshIfStale);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _refreshIfStale() {
    final bloc = context.read<WeatherBloc>();
    if (bloc.state case WeatherSuccess(
      :final weather,
      isRefreshing: false,
    ) when DateTime.now().difference(weather.loadedAt) > widget.staleAfter) {
      bloc.add(FetchWeather());
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<WeatherBloc>();
    final finished = bloc.stream.firstWhere(
      (state) =>
          state is WeatherFailure ||
          (state is WeatherSuccess && !state.isRefreshing),
      orElse: () => bloc.state,
    );
    bloc.add(FetchWeather());
    await finished;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        color: NimbusColors.pine,
        backgroundColor: NimbusColors.sun,
        edgeOffset: MediaQuery.paddingOf(context).top,
        onRefresh: _refresh,
        child: BlocConsumer<WeatherBloc, WeatherState>(
          listenWhen:
              (_, state) =>
                  state is WeatherSuccess && state.refreshFailure != null,
          listener: (context, state) {
            final failure = (state as WeatherSuccess).refreshFailure!;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(content: Text('${failure.title}. ${failure.message}')),
              );
          },
          builder:
              (context, state) => switch (state) {
                WeatherSuccess(:final weather, :final isRefreshing) =>
                  WeatherView(
                    weather: weather,
                    isRefreshing: isRefreshing,
                    onRefresh:
                        () => context.read<WeatherBloc>().add(FetchWeather()),
                  ),
                WeatherFailure(:final failure) => LoadErrorView(
                  failure: failure,
                  onRetry:
                      () => context.read<WeatherBloc>().add(FetchWeather()),
                ),
                WeatherInitial() || WeatherLoading() => const _Loading(),
              },
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return QuietScene(
      isMoving: true,
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(28, 72, 28, 28),
        child: Semantics(
          liveRegion: true,
          child: Text(
            'Finding the weather where you are',
            style: mona(34, weight: 620, width: 108, height: 1.12),
          ),
        ),
      ),
    );
  }
}
