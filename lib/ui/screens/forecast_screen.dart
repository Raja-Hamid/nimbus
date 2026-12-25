import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:nimbus/bloc/forecast_bloc.dart';
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/ui/widgets/background_gradient.dart';
import 'package:nimbus/ui/widgets/load_error_view.dart';
import 'package:url_launcher/url_launcher.dart';

class ForecastScreen extends StatefulWidget {
  const ForecastScreen({super.key});

  @override
  State<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<ForecastScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          35.w,
          (1.5 * kToolbarHeight).h,
          35.w,
          max(20.w, MediaQuery.paddingOf(context).bottom + 8),
        ),
        child: BackgroundGradient(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: BlocBuilder<ForecastBloc, ForecastState>(
                  builder:
                      (context, state) => switch (state) {
                        ForecastInitial() => const SizedBox.shrink(),
                        ForecastLoading() => const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                        ForecastFailure(:final failure) => LoadErrorView(
                          failure: failure,
                          onRetry:
                              () => context.read<ForecastBloc>().add(
                                FetchForecast(),
                              ),
                        ),
                        ForecastSuccess(:final forecast) => Column(
                          children: [
                            Expanded(
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                itemCount: forecast.length,
                                itemBuilder:
                                    (_, i) => _buildForecastCard(forecast[i]),
                              ),
                            ),
                            _buildAttribution(),
                          ],
                        ),
                      },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const BackButton(color: Colors.white),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '7-Day Forecast',
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        // Balances the back button so that the title stays centred.
        const SizedBox(width: kMinInteractiveDimension),
      ],
    );
  }

  Widget _buildForecastCard(Forecast day) {
    final dateStr = DateFormat('EEE, MMM d').format(day.day);

    return Container(
      margin: EdgeInsets.symmetric(vertical: 10.h),
      padding: EdgeInsets.all(18.h),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha((0.25 * 255).round()),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: Colors.white.withAlpha((0.15 * 255).round())),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateStr,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(width: 8.w),
              Flexible(
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 6.h,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha((0.1 * 255).round()),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      day.conditionLabel,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: _buildChip('🌡 Avg', '${day.tAvg}°C')),
              SizedBox(width: 8.w),
              Expanded(child: _buildChip('🔻 Min', '${day.tMin}°C')),
              SizedBox(width: 8.w),
              Expanded(child: _buildChip('🔺 Max', '${day.tMax}°C')),
            ],
          ),
          SizedBox(height: 12.h),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12.w,
            runSpacing: 8.h,
            children: [
              _buildDetail('🌧 Rain/snow: ${day.precipitation} mm'),
              _buildDetail('💨 Max wind: ${day.maxWind} km/h'),
              if (day.precipitationChance != null)
                _buildDetail(
                  '☔ Chance of rain or snow: ${day.precipitationChance}%',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, String value) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha((0.08 * 255).round()),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$label\n$value',
          style: TextStyle(color: Colors.white, fontSize: 13.sp),
        ),
      ),
    );
  }

  Widget _buildDetail(String text) {
    return Text(text, style: TextStyle(color: Colors.white, fontSize: 13.sp));
  }

  /// Open-Meteo's licence requires these links next to its data.
  Widget _buildAttribution() {
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        _buildLink('Weather data by Open-Meteo.com', 'https://open-meteo.com/'),
        _buildLink('CC BY 4.0', 'https://creativecommons.org/licenses/by/4.0/'),
      ],
    );
  }

  Widget _buildLink(String text, String url) {
    return TextButton(
      onPressed:
          () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white70,
          fontSize: 13,
          decoration: TextDecoration.underline,
          decorationColor: Colors.white70,
        ),
      ),
    );
  }
}
