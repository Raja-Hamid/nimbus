import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nimbus/services/load_failure.dart';

class LoadErrorView extends StatelessWidget {
  final LoadFailure failure;
  final VoidCallback onRetry;

  const LoadErrorView({
    super.key,
    required this.failure,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final openSettings = switch (failure) {
      LoadFailure.permissionDeniedForever => Geolocator.openAppSettings,
      LoadFailure.locationOff => Geolocator.openLocationSettings,
      _ => null,
    };

    // Scrollable so that pull-to-refresh also works on the error screen.
    return LayoutBuilder(
      builder:
          (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: constraints.maxHeight,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    failure.message,
                    style: TextStyle(color: Colors.white, fontSize: 16.sp),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 20.h),
                  if (openSettings != null)
                    _button('Open settings', () => openSettings()),
                  _button('Try again', onRetry),
                ],
              ),
            ),
          ),
    );
  }

  Widget _button(String label, VoidCallback onPressed) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white54),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}
