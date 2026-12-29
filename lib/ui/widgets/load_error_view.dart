import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:nimbus/services/load_failure.dart';
import 'package:nimbus/ui/landscape/quiet_scene.dart';
import 'package:nimbus/ui/theme.dart';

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

    return QuietScene(
      isMoving: false,
      // Scrollable so that pull-to-refresh also works on the error screen.
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverSafeArea(
            minimum: const EdgeInsets.fromLTRB(28, 72, 28, 28),
            sliver: SliverToBoxAdapter(
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        container: true,
                        header: true,
                        liveRegion: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              failure.title,
                              style: mona(
                                34,
                                weight: 620,
                                width: 108,
                                height: 1.12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              failure.message,
                              style: mona(17, weight: 460, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: onRetry,
                            child: const Text('Try again'),
                          ),
                          if (openSettings != null)
                            TextButton(
                              onPressed: () => openSettings(),
                              child: const Text('Open settings'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
