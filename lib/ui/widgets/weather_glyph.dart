import 'package:flutter/material.dart';
import 'package:nimbus/models/sky.dart';
import 'package:nimbus/ui/landscape/shapes.dart';
import 'package:nimbus/ui/theme.dart';

/// A small picture of [sky] in the shapes of the Nimbus logo. Decorative: say
/// the same in text or semantics nearby.
class WeatherGlyph extends StatelessWidget {
  final Sky sky;
  final double size;

  const WeatherGlyph(this.sky, {super.key, this.size = 32});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(sky));
}

class _GlyphPainter extends CustomPainter {
  final Sky sky;

  const _GlyphPainter(this.sky);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final sun = Paint()..color = NimbusColors.sun;
    final cloud = Paint()..color = NimbusColors.frost;
    final rain = Paint()..color = NimbusColors.rain;

    if (sky == Sky.clear) {
      canvas.drawCircle(const Offset(16, 16), 9, sun);
      return;
    }
    if (sky == Sky.partlyCloudy) {
      canvas.drawCircle(const Offset(21, 11), 7.5, sun);
      canvas.drawPath(cloudPath(const Offset(14, 26), 24), cloud);
      return;
    }
    if (sky == Sky.fog) {
      final line =
          Paint()
            ..color = NimbusColors.frost
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round;
      for (final (y, left, right) in const [
        (9.0, 9.0, 25.0),
        (16.0, 5.0, 21.0),
        (23.0, 11.0, 27.0),
      ]) {
        canvas.drawLine(Offset(left, y), Offset(right, y), line);
      }
      return;
    }
    final base = sky == Sky.cloudy ? 24.0 : 19.0;
    canvas.drawPath(cloudPath(Offset(16, base), 28), cloud);
    switch (sky) {
      case Sky.rain:
        for (final x in const [9.0, 16.0, 23.0]) {
          canvas.drawPath(dropPath(Offset(x, x == 16 ? 23 : 21), 7), rain);
        }
      case Sky.snow:
        for (final x in const [9.0, 16.0, 23.0]) {
          canvas.drawCircle(Offset(x, x == 16 ? 27 : 24), 2, cloud);
        }
      case Sky.thunder:
        canvas.drawPath(boltPath(const Offset(16, 17), 14), sun);
      default:
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.sky != sky;
}
