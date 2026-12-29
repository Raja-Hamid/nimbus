import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/landscape/shapes.dart';
import 'package:nimbus/ui/landscape/sky_light.dart';
import 'package:nimbus/ui/landscape/terrain.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/words.dart';

/// Shares one [Terrain] between the layers of the scene.
class TerrainCache {
  final Weather weather;
  final double side;
  Terrain? _terrain;

  TerrainCache(this.weather, {required this.side});

  Terrain at(Size size) =>
      _terrain?.size == size
          ? _terrain!
          : _terrain = Terrain(weather, size, side: side);
}

/// The sky at the chosen time, behind the text, and its stars.
class OverheadPainter extends CustomPainter {
  final TerrainCache cache;
  final ValueNotifier<double> cursor;

  OverheadPainter(this.cache, this.cursor) : super(repaint: cursor);

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = terrain.overheadAt(cursor.value),
    );
    final cover = terrain.cloudCoverAt(terrain.xOf(cursor.value));
    final night = _starlight(terrain, cursor.value) * (1 - cover);
    _paintStars(canvas, size.width, (0, terrain.landTop), (_) => night);
  }

  @override
  bool shouldRepaint(OverheadPainter old) => old.cache != cache;
}

double _starlight(Terrain terrain, double hour) =>
    ((-terrain.sunHeightAt(hour) - 0.15) * 3).clamp(0.0, 1.0);

void _paintStars(
  Canvas canvas,
  double width,
  (double, double) height,
  double Function(double x) brightnessAt,
) {
  final (top, bottom) = height;
  final random = Random(top.round());
  final count = width * (bottom - top) ~/ 2600;
  for (var i = 0; i < count; i++) {
    final x = random.nextDouble() * width;
    final y = top + random.nextDouble() * (bottom - top);
    final radius = 0.5 + random.nextDouble() * 0.7;
    final alpha = brightnessAt(x) * 0.7;
    if (alpha < 0.05) continue;
    canvas.drawCircle(
      Offset(x, y),
      radius,
      Paint()..color = NimbusColors.frost.withValues(alpha: alpha),
    );
  }
}

/// The sky above every hour, fading into [OverheadPainter] towards the text.
class PanoramaPainter extends CustomPainter {
  final TerrainCache cache;

  const PanoramaPainter(this.cache);

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    final top = terrain.landTop;
    _paintFading(canvas, terrain, (sky) => sky.top, 3.5, top - 24, top + 90);
    _paintFading(canvas, terrain, (sky) => sky.low, 0.7, top + 60, top + 215);
    if (terrain.hours.length < 2) return;
    _paintStars(
      canvas,
      size.width,
      (top + 20, top + 170),
      (x) =>
          _starlight(terrain, terrain.hourAt(x)) *
          (1 - terrain.cloudCoverAt(x)),
    );
  }

  void _paintFading(
    Canvas canvas,
    Terrain terrain,
    Color Function(SkyColors) pick,
    double blur,
    double from,
    double to,
  ) {
    final area = Rect.fromLTRB(
      0,
      from,
      terrain.size.width,
      terrain.size.height,
    );
    canvas.saveLayer(area, Paint());
    canvas.drawRect(
      area,
      Paint()..shader = terrain.across(pick, blur: blur).createShader(area),
    );
    canvas.drawRect(
      // Beyond the layer, whose edge would otherwise show as a faint line.
      area.inflate(4),
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          Offset(0, from),
          Offset(0, to),
          // Eased, so that no edge shows where it starts.
          const [Color(0x00000000), Color(0x40000000), Color(0xFF000000)],
          const [0, 0.35, 1],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(PanoramaPainter old) => old.cache != cache;
}

/// The sun or moon above the chosen time.
class OrbPainter extends CustomPainter {
  final TerrainCache cache;
  final ValueNotifier<double> cursor;
  final Animation<double> rise;

  OrbPainter(this.cache, this.cursor, this.rise)
    : super(repaint: Listenable.merge([cursor, rise]));

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    final height = terrain.sunHeightAt(cursor.value);
    final x = terrain.xOf(cursor.value);
    final isSun = height >= 0;
    final radius = isSun ? 23.0 : 19.0;
    // Fully behind the ridge at sunrise and sunset.
    final center = Offset(
      x,
      ui.lerpDouble(
        terrain.ridgeAt(x, rise.value) + radius,
        terrain.landTop + 40,
        pow(height.abs() * rise.value, 0.7).toDouble(),
      )!,
    );
    // Paler behind cloud, but still there to show day or night.
    final cover = pow(terrain.cloudCoverAt(x), 3).toDouble();
    final color = (isSun ? NimbusColors.sun : const Color(0xFFF3EFE0))
        .withValues(alpha: 1 - 0.7 * cover);
    final glow = Rect.fromCircle(center: center, radius: radius * 3.4);
    canvas.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: (isSun ? 0.55 : 0.28) * (1 - cover)),
            color.withValues(alpha: 0),
          ],
          stops: const [0.2, 1],
        ).createShader(glow),
    );
    if (isSun) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    } else {
      final phase = moonPhase(terrain.hours[cursor.value.round()].time);
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = color.withValues(alpha: 0.16),
      );
      canvas.drawPath(moonPath(center, radius, phase), Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(OrbPainter old) => old.cache != cache;
}

/// Clouds above the cloudy hours, bigger where they cover more of the sky.
class CloudPainter extends CustomPainter {
  final TerrainCache cache;

  const CloudPainter(this.cache);

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    final all = Offset.zero & size;
    final shader = terrain
        .across((colors) => colors.cloud, blur: 1.5)
        .createShader(all);
    for (final (row, alpha, lift, seed) in const [
      (0, 0.45, 26.0, 3),
      (1, 0.95, 0.0, 11),
    ]) {
      final random = Random(seed);
      final path = Path();
      final covered = <(double, double)>[];
      var x = row == 0 ? 10.0 : -14.0;
      while (x < size.width + 40) {
        final cover = terrain.cloudCoverAt(x);
        final chance = random.nextDouble();
        final nudge = random.nextDouble();
        final flipped = random.nextBool();
        // Scattered cloud leaves gaps; full cover closes them.
        if (cover > 0.12 && chance < cover * 1.25) {
          final width = 34 + 74 * cover * (0.7 + 0.5 * nudge);
          path.addPath(
            cloudPath(
              Offset(x, terrain.cloudBase - lift - nudge * 14),
              width,
              flipped: flipped,
            ),
            Offset.zero,
          );
          covered.add((x - width * 0.4, x + width * 0.4));
        }
        x += 40 + 16 * nudge;
      }
      if (row == 1) {
        // A short shower can fall between two clouds, so give it its own.
        for (final x in _wetCenters(terrain)) {
          if (covered.any((span) => span.$1 <= x && x <= span.$2)) continue;
          path.addPath(
            cloudPath(Offset(x, terrain.cloudBase), 72),
            Offset.zero,
          );
        }
      }
      canvas.saveLayer(
        all,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas.drawPath(path, Paint()..shader = shader);
      canvas.restore();
    }

    // Lightning doesn't flash, which could trigger seizures.
    for (var i = 0; i < terrain.hours.length; i += 3) {
      final near = terrain.hours.skip(i).take(3).toList();
      final first = near.indexWhere(
        (hour) => hour.sky == Sky.thunder && hour.isWet,
      );
      if (first < 0) continue;
      canvas.drawPath(
        boltPath(
          Offset(terrain.xOf((i + first).toDouble()), terrain.cloudBase - 4),
          36,
        ),
        Paint()..color = NimbusColors.sun,
      );
    }
  }

  /// The middle of each run of wet hours.
  static Iterable<double> _wetCenters(Terrain terrain) sync* {
    final hours = terrain.hours;
    int? start;
    for (var i = 0; i <= hours.length; i++) {
      final isWet = i < hours.length && hours[i].isWet;
      if (isWet) {
        start ??= i;
      } else if (start != null) {
        yield terrain.xOf((start + i - 1) / 2);
        start = null;
      }
    }
  }

  @override
  bool shouldRepaint(CloudPainter old) => old.cache != cache;
}

/// Rain and snow falling on the wet hours.
class FallPainter extends CustomPainter {
  final TerrainCache cache;
  final Animation<double> fall;
  final Animation<double> rise;

  FallPainter(this.cache, this.fall, this.rise)
    : super(repaint: Listenable.merge([fall, rise]));

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    final random = Random(5);
    final rain = Path();
    final snow = Path();
    final count = size.width ~/ 1.8;
    for (var i = 0; i < count; i++) {
      final x = random.nextDouble() * size.width;
      final start = random.nextDouble();
      final pick = random.nextDouble();
      final hour = terrain.hours[terrain.hourAt(x).round()];
      if (!hour.isWet || pick > _density(hour)) continue;
      final top = terrain.cloudBase;
      final isSnow = hour.sky == Sky.snow;
      // Whole numbers of falls, so that the animation repeats without a jump.
      final falls = isSnow ? 1 : 5 + (pick * 100).floor() % 3;
      final progress = (start + fall.value * falls) % 1;
      final distance = terrain.ridgeAt(x, rise.value) - top;
      final y = top + distance * progress;
      if (isSnow) {
        final sway = sin((progress + start) * 2 * pi) * 4;
        snow.addOval(
          Rect.fromCircle(center: Offset(x + sway, y), radius: 1.2 + start),
        );
      } else {
        rain
          // Slanted around its hour, and little enough to stay within it.
          ..moveTo(x + (0.5 - progress) * distance * 0.1, y)
          ..relativeLineTo(-1.3, 13);
      }
    }
    canvas.drawPath(
      rain,
      Paint()
        ..color = NimbusColors.rain.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.7,
    );
    canvas.drawPath(snow, Paint()..color = NimbusColors.frost);
  }

  static double _density(Hour hour) =>
      (0.3 + hour.precipitation / 4).clamp(0.3, 1.0);

  @override
  bool shouldRepaint(FallPainter old) => old.cache != cache;
}

/// The land, whose ridge is the temperature.
class GroundPainter extends CustomPainter {
  final TerrainCache cache;
  final Animation<double> rise;

  GroundPainter(this.cache, this.rise) : super(repaint: rise);

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    _paintFog(canvas, terrain);

    final land =
        terrain.ridge(rise.value)
          ..lineTo(size.width + 4, size.height + 1)
          ..lineTo(0, size.height + 1)
          ..close();
    canvas.drawPath(
      land,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, terrain.landTop + 142),
          Offset(0, terrain.axisTop),
          const [Color(0xFF3B7560), NimbusColors.pine],
        ),
    );
    _paintFrost(canvas, terrain);
  }

  void _paintFrost(Canvas canvas, Terrain terrain) {
    final frost = Path();
    double depth(double x) {
      final below = -terrain.temperatureAt(x);
      return below < 0 ? 0 : min(3 + below * 1.6, 13);
    }

    for (var x = 0.0; x < terrain.size.width; x += 2) {
      final (from, to) = (depth(x), depth(x + 2));
      if (from == 0 && to == 0) continue;
      final (y, nextY) = (
        terrain.ridgeAt(x, rise.value),
        terrain.ridgeAt(x + 2, rise.value),
      );
      // Overlaps the next piece slightly to hide the seam.
      frost.addPolygon([
        Offset(x, y - 1),
        Offset(x + 2.5, nextY - 1),
        Offset(x + 2.5, nextY + to),
        Offset(x, y + from),
      ], true);
    }
    canvas.drawPath(frost, Paint()..color = NimbusColors.frost);
  }

  void _paintFog(Canvas canvas, Terrain terrain) {
    final random = Random(2);
    final paint =
        Paint()
          ..color = NimbusColors.frost.withValues(alpha: 0.3)
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round;
    for (var i = 0; i < terrain.hours.length; i++) {
      if (terrain.hours[i].sky != Sky.fog) continue;
      final x = terrain.xOf(i.toDouble());
      for (var line = 0; line < 3; line++) {
        final y = terrain.ridgeAt(x, rise.value) - 14 - line * 16;
        final shift = (random.nextDouble() - 0.5) * 24;
        final half = 14 + random.nextDouble() * 16;
        canvas.drawLine(
          Offset(x + shift - half, y),
          Offset(x + shift + half, y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(GroundPainter old) => old.cache != cache;
}

/// The hours under the land, its warmest and coldest points, and the marker.
class AxisPainter extends CustomPainter {
  final TerrainCache cache;
  final ValueNotifier<double> cursor;
  final Animation<double> rise;
  final TextScaler textScaler;
  final Words words;

  AxisPainter(
    this.cache,
    this.cursor,
    this.rise, {
    required this.textScaler,
    required this.words,
  }) : super(repaint: Listenable.merge([cursor, rise]));

  @override
  void paint(Canvas canvas, Size size) {
    final terrain = cache.at(size);
    final hours = terrain.hours;
    final x = terrain.xOf(cursor.value);
    final ridge = terrain.ridgeAt(x, rise.value);

    canvas.drawLine(
      Offset(x, ridge),
      Offset(x, terrain.axisTop + 4),
      Paint()
        ..color = NimbusColors.sun.withValues(alpha: 0.7)
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(Offset(x, ridge), 9, Paint()..color = NimbusColors.pine);
    canvas.drawCircle(Offset(x, ridge), 6, Paint()..color = NimbusColors.sun);

    final labels = _labels;
    final widest = labels.map((label) => label.width).reduce(max);
    final hourWidth = terrain.xOf(1) - terrain.xOf(0);
    final step = const [
      2,
      3,
      4,
      6,
      8,
      12,
      24,
    ].firstWhere((step) => step * hourWidth >= widest + 14, orElse: () => 24);
    for (var i = 0; i < hours.length; i += step) {
      final label = labels[i];
      final left = (terrain.xOf(i.toDouble()) - label.width / 2).clamp(
        12.0,
        max(12.0, size.width - label.width - 12),
      );
      label.paint(canvas, Offset(left.toDouble(), terrain.axisTop + 10));
    }

    for (final (i, label) in _extremes) {
      final at = terrain.xOf(i.toDouble());
      // The marker would cover it, and shows the same number.
      if ((at - x).abs() < 26) continue;
      final top = terrain.ridgeAt(at, rise.value) + 15;
      if (top + label.height > terrain.axisTop + 8) continue;
      label.paint(canvas, Offset(at - label.width / 2, top));
    }
  }

  // Kept between frames, because laying out text is slow.
  late final _labels = [
    for (final (i, hour) in cache.weather.hours.indexed)
      _text(i == 0 ? 'Now' : words.hour(hour.time)),
  ];

  /// The warmest and coldest hour of the ridge. Now is left out: its measured
  /// temperature isn't the one that the ridge is drawn from.
  late final _extremes = () {
    final hours = cache.weather.hours;
    final temperatures = [
      cache.weather.forecastTemperature ?? hours.first.temperature,
      for (final hour in hours.skip(1)) hour.temperature,
    ];
    return [
      for (final i in {
        temperatures.indexOf(temperatures.reduce(max)),
        temperatures.indexOf(temperatures.reduce(min)),
      })
        if (i > 0) (i, _text(degrees(temperatures[i]), weight: 640)),
    ];
  }();

  TextPainter _text(String text, {double weight = 480}) => TextPainter(
    text: TextSpan(text: text, style: mona(13, weight: weight)),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(AxisPainter old) =>
      old.cache != cache ||
      old.textScaler != textScaler ||
      old.words.use24Hour != words.use24Hour;
}
