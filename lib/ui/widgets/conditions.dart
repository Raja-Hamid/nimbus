import 'package:flutter/material.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/words.dart';

/// Today's measurements that the landscape doesn't show.
class Conditions extends StatelessWidget {
  final Weather weather;

  const Conditions(this.weather, {super.key});

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    final facts = [
      if (weather.sunrise case final sunrise?) ('Sunrise', words.time(sunrise)),
      if (weather.sunset case final sunset?) ('Sunset', words.time(sunset)),
      if (weather.windSpeed case final speed?)
        (
          switch (weather.windDirection) {
            final direction? when speed.round() > 0 =>
              '${windOrigin(direction)} wind',
            _ => 'Wind',
          },
          speed.round() == 0 ? 'Calm' : '${speed.round()} km/h',
        ),
      if (weather.humidity case final humidity?) ('Humidity', '$humidity%'),
      if (weather.days.firstOrNull?.uvMax case final uv?)
        ('Highest UV index', '${uv.round()} (${_uvLevel(uv.round())})'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final columns = constraints.maxWidth < 270 * scale ? 1 : 2;
        final width = (constraints.maxWidth - 16 * (columns - 1)) / columns;
        return Wrap(
          spacing: 16,
          runSpacing: 20,
          children: [
            for (final (name, value) in facts)
              SizedBox(
                width: width,
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: mona(
                          14,
                          height: 1.35,
                          color: NimbusColors.lichen,
                        ),
                      ),
                      Text(value, style: mona(20, weight: 560, height: 1.3)),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The World Health Organization's levels.
  static String _uvLevel(int uv) => switch (uv) {
    <= 2 => 'low',
    <= 5 => 'moderate',
    <= 7 => 'high',
    <= 10 => 'very high',
    _ => 'extreme',
  };
}
