import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';
import 'package:nimbus/bloc/forecast_bloc.dart';
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/ui/screens/forecast_screen.dart';
import 'package:nimbus/ui/widgets/background_gradient.dart';
import 'package:nimbus/ui/widgets/live_date_time.dart';
import 'package:nimbus/ui/widgets/load_error_view.dart';
import 'package:nimbus/ui/widgets/open_meteo_credit.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  @override
  Widget build(BuildContext context) {
    final systemBars = MediaQuery.paddingOf(context);
    final topSpace = (1.5 * kToolbarHeight).h;
    final bottomSpace = max(20.w, systemBars.bottom + 8);

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      body: RefreshIndicator(
        onRefresh: () async {
          final bloc = context.read<WeatherBloc>();
          final finished = bloc.stream.firstWhere(
            (state) =>
                state is WeatherFailure ||
                (state is WeatherSuccess && !state.isRefreshing),
            orElse: () => bloc.state,
          );
          bloc.add(FetchWeather());
          await finished;
        },
        child: Stack(
          children: [
            // Placed as on the forecast screen, so that the background doesn't
            // move between them.
            Padding(
              padding: EdgeInsets.fromLTRB(35.w, topSpace, 35.w, bottomSpace),
              child: const BackgroundGradient(child: SizedBox.expand()),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(35.w, systemBars.top, 35.w, 0),
              child: BlocConsumer<WeatherBloc, WeatherState>(
                listenWhen:
                    (_, state) =>
                        state is WeatherSuccess && state.refreshFailure != null,
                listener: (context, state) {
                  final failure = (state as WeatherSuccess).refreshFailure!;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(failure.message)));
                },
                builder: (context, state) {
                  if (state is WeatherSuccess) {
                    return SizedBox(
                      width: MediaQuery.of(context).size.width,
                      height: MediaQuery.of(context).size.height,
                      child: SingleChildScrollView(
                        physics: AlwaysScrollableScrollPhysics(),
                        // Inside the scroll view, so that content scrolls up
                        // to the status bar and behind the navigation bar.
                        padding: EdgeInsets.only(
                          top: max(8, topSpace - systemBars.top),
                          bottom: bottomSpace,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                state.weather.city,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w300,
                                  fontFamily: 'SAN FRANCISCO',
                                  fontSize: 18.sp,
                                ),
                                textAlign: TextAlign.start,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Good ${state.weather.phase[0].toUpperCase()}${state.weather.phase.substring(1)}!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'SAN FRANCISCO',
                                  fontSize: 25.sp,
                                ),
                                textAlign: TextAlign.start,
                              ),
                            ),
                            SizedBox(height: 12.h),
                            Lottie.asset(state.condition),
                            Text(
                              '${state.weather.temperature.round()}°C',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 55.sp,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              state.weather.condition.toUpperCase(),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 25.sp,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            LiveDateTime(),
                            SizedBox(height: 6.h),
                            Table(
                              columnWidths: const {
                                0: FlexColumnWidth(),
                                1: FlexColumnWidth(),
                              },
                              children: [
                                TableRow(
                                  children: [
                                    _buildInfoTile(
                                      'Sunrise',
                                      'assets/images/sunrise.png',
                                      _formatTime(state.weather.sunrise),
                                    ),
                                    _buildInfoTile(
                                      'Sunset',
                                      'assets/images/sunset.png',
                                      _formatTime(state.weather.sunset),
                                    ),
                                  ],
                                ),
                                TableRow(
                                  children: [
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 15.h,
                                      ),
                                      child: Divider(
                                        color: Colors.grey.withAlpha(
                                          (0.5 * 255).round(),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 15.h,
                                      ),
                                      child: Divider(
                                        color: Colors.grey.withAlpha(
                                          (0.5 * 255).round(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                TableRow(
                                  children: [
                                    _buildInfoTile(
                                      'Temp Max',
                                      'assets/images/tempHigh.png',
                                      _formatTemp(state.weather.tempMax),
                                    ),
                                    _buildInfoTile(
                                      'Temp Min',
                                      'assets/images/tempLow.png',
                                      _formatTemp(state.weather.tempMin),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            // Only the temperature range comes from Open-Meteo.
                            if (state.weather.tempMax != null)
                              const OpenMeteoCredit(),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white.withAlpha(
                                  (0.1 * 255).round(),
                                ),
                                shadowColor: Colors.white.withAlpha(
                                  (0.2 * 255).round(),
                                ),
                                elevation: 8,
                                padding: EdgeInsets.symmetric(vertical: 16.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30.r),
                                  side: BorderSide(
                                    color: Colors.white.withAlpha(
                                      (0.3 * 255).round(),
                                    ),
                                  ),
                                ),
                                minimumSize: Size(double.infinity, 50.h),
                              ),
                              child: Text(
                                'View 7-Day Forecast',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder:
                                        (context) => BlocProvider(
                                          create:
                                              (context) => ForecastBloc(
                                                state.weather.position,
                                              )..add(FetchForecast()),
                                          child: const ForecastScreen(),
                                        ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  } else if (state is WeatherFailure) {
                    return LoadErrorView(
                      failure: state.failure,
                      onRetry:
                          () => context.read<WeatherBloc>().add(FetchWeather()),
                    );
                  } else {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime? time) =>
      time == null ? '–' : DateFormat.jm().format(time);

  String _formatTemp(double? temp) => temp == null ? '–' : '${temp.round()}°C';

  Widget _buildInfoTile(String label, String assetPath, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Image.asset(assetPath, scale: 8),
        SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w300,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
