import 'dart:math';

import 'package:flutter/material.dart';
import 'package:nimbus/ui/theme.dart';

/// Rolling hills at dawn, for when there is no weather to draw. [child] sits
/// in the sky.
class QuietScene extends StatefulWidget {
  final Widget child;

  /// Whether the hills roll by, to show that something is happening.
  final bool isMoving;

  const QuietScene({super.key, required this.child, required this.isMoving});

  @override
  State<QuietScene> createState() => _QuietSceneState();
}

class _QuietSceneState extends State<QuietScene>
    with SingleTickerProviderStateMixin {
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(QuietScene old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    if (widget.isMoving && !prefersStillness(context)) {
      if (!_drift.isAnimating) _drift.repeat();
    } else {
      _drift.stop();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _HillsPainter(_drift),
      child: SizedBox.expand(child: widget.child),
    );
  }
}

class _HillsPainter extends CustomPainter {
  final Animation<double> drift;

  _HillsPainter(this.drift) : super(repaint: drift);

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C2A5C), Color(0xFF34406F), Color(0xFFA35F52)],
          stops: [0, 0.55, 0.86],
        ).createShader(all),
    );
    _paintHill(canvas, size, 0.80, 26, 1, const Color(0xFF3B7560));
    _paintHill(canvas, size, 0.87, 20, 2, NimbusColors.pine);
  }

  void _paintHill(
    Canvas canvas,
    Size size,
    double level,
    double swing,
    int speed,
    Color color,
  ) {
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final angle = 2 * pi * (x / 420 + drift.value * speed) + speed * 2;
      path.lineTo(
        x,
        size.height * level +
            sin(angle) * swing +
            sin(angle * 2 + 1) * swing * 0.35,
      );
    }
    path
      ..lineTo(size.width + 6, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HillsPainter old) => old.drift != drift;
}
