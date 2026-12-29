import 'dart:math';

import 'package:flutter/painting.dart';

/// The cloud from the Nimbus logo, standing on [base] and [width] wide. It is
/// 0.58 times as high.
Path cloudPath(Offset base, double width, {bool flipped = false}) {
  const circles = [
    (0.163, 0.163, 0.163),
    (0.419, 0.360, 0.225),
    (0.694, 0.233, 0.143),
    (0.868, 0.132, 0.132),
  ];
  double x(double share) =>
      base.dx + ((flipped ? 1 - share : share) - 0.5) * width;
  final path = Path()..fillType = PathFillType.nonZero;
  for (final (cx, cy, radius) in circles) {
    path.addOval(
      Rect.fromCircle(
        center: Offset(x(cx), base.dy - cy * width),
        radius: radius * width,
      ),
    );
  }
  path.addRect(
    Rect.fromPoints(
      Offset(x(0.163), base.dy - 0.2 * width),
      Offset(x(0.868), base.dy),
    ),
  );
  return path;
}

/// The raindrop from the logo, with its tip at [tip].
Path dropPath(Offset tip, double height) {
  final radius = height * 0.36;
  final center = Offset(tip.dx, tip.dy + height - radius);
  final angle = acos(radius / (height - radius));
  return Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(center.dx + radius * sin(angle), center.dy - radius * cos(angle))
    ..arcTo(
      Rect.fromCircle(center: center, radius: radius),
      angle - pi / 2,
      2 * pi - 2 * angle,
      false,
    )
    ..close();
}

Path boltPath(Offset top, double height) =>
    Path()..addPolygon([
      for (final (x, y) in const [
        (0.10, 0.0),
        (-0.28, 0.56),
        (-0.02, 0.56),
        (-0.14, 1.0),
        (0.28, 0.38),
        (0.02, 0.38),
        (0.22, 0.0),
      ])
        top + Offset(x * height, y * height),
    ], true);

/// The lit part of the moon at [phase], from 0 at one new moon to 1 at the
/// next, as seen from the northern hemisphere.
Path moonPath(Offset center, double radius, double phase) {
  final waxing = phase < 0.5;
  // The edge of the shadow is half an ellipse, this wide to the lit side.
  final edge = radius * cos(2 * pi * phase);
  final disc = Rect.fromCircle(center: center, radius: radius);
  final shadow = Rect.fromCenter(
    center: center,
    width: 2 * edge.abs(),
    height: 2 * radius,
  );
  final side = waxing ? 1.0 : -1.0;
  final crescent = edge > 0;
  return Path()
    ..arcTo(disc, -pi / 2, side * pi, true)
    ..arcTo(shadow, pi / 2, (crescent ? -side : side) * pi, false)
    ..close();
}
