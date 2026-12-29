import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/landscape/painters.dart';
import 'package:nimbus/ui/landscape/terrain.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/words.dart';

/// The coming 24 hours as one landscape, with the weather at the chosen time
/// written in its sky.
class Landscape extends StatefulWidget {
  final Weather weather;

  /// The scene fills at least this much, so that it looks the same whatever
  /// the text needs.
  final double minHeight;

  /// Kept at the colour high in the sky.
  final ValueNotifier<Color> overhead;

  /// Whether the sky is on screen. Rain stops falling when it isn't.
  final ValueListenable<bool> isSkyInView;

  const Landscape({
    super.key,
    required this.weather,
    required this.minHeight,
    required this.overhead,
    required this.isSkyInView,
  });

  @override
  State<Landscape> createState() => _LandscapeState();
}

class _LandscapeState extends State<Landscape> with TickerProviderStateMixin {
  /// The chosen time, in hours from now.
  final _cursor = ValueNotifier<double>(0);
  final _hour = ValueNotifier<int>(0);
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final _riseCurve = CurvedAnimation(
    parent: _rise,
    curve: Curves.easeOutCubic,
  );
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );
  late final _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  )..addListener(_onGlide);
  double _glideFrom = 0, _glideTo = 0;
  late TerrainCache _cache;
  double? _side;

  List<Hour> get _hours => widget.weather.hours;
  bool get _still => prefersStillness(context);

  @override
  void initState() {
    super.initState();
    _cursor.addListener(_onCursor);
    widget.isSkyInView.addListener(_updateFall);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final edges = MediaQuery.paddingOf(context);
    final gestures = MediaQuery.systemGestureInsetsOf(context);
    // Clear of the notch, and of the edges where Android's back swipe starts.
    final side = [
      28.0,
      max(edges.left, edges.right) + 12,
      max(gestures.left, gestures.right) + 12,
    ].reduce(max);
    if (side != _side) {
      _side = side;
      _cache = TerrainCache(widget.weather, side: side);
    }
    if (_still) {
      _rise.value = 1;
    } else if (_rise.value == 0) {
      _rise.forward();
    }
    _updateFall();
  }

  @override
  void didUpdateWidget(Landscape old) {
    super.didUpdateWidget(old);
    if (old.weather == widget.weather) return;
    // Hours have passed since, so the old choice is a different time.
    _glide.stop();
    _cache = TerrainCache(widget.weather, side: _side!);
    // Without the listener, because a scene that is being built has no size yet.
    // WeatherView has already set the overhead colour.
    _cursor
      ..removeListener(_onCursor)
      ..value = 0
      ..addListener(_onCursor);
    _hour.value = 0;
    _updateFall();
  }

  void _updateFall() {
    if (!_still &&
        widget.isSkyInView.value &&
        _hours.any((hour) => hour.isWet)) {
      if (!_fall.isAnimating) _fall.repeat();
    } else {
      _fall.stop();
    }
  }

  @override
  void dispose() {
    widget.isSkyInView.removeListener(_updateFall);
    _rise.dispose();
    _fall.dispose();
    _glide.dispose();
    _riseCurve.dispose();
    _cursor.dispose();
    _hour.dispose();
    super.dispose();
  }

  void _onCursor() {
    widget.overhead.value = _cache.at(context.size!).overheadAt(_cursor.value);
    _hour.value = _cursor.value.round();
  }

  void _onGlide() {
    final t = Curves.easeInOutCubic.transform(_glide.value);
    _cursor.value = _glideFrom + (_glideTo - _glideFrom) * t;
  }

  void _glideToHour(int hour) {
    if (_still) {
      _cursor.value = hour.toDouble();
      return;
    }
    _glideFrom = _cursor.value;
    _glideTo = hour.toDouble();
    _glide.forward(from: 0);
  }

  void _follow(Offset position) {
    _glide.stop();
    final previous = _hour.value;
    _cursor.value = _cache.at(context.size!).hourAt(position.dx);
    if (_hour.value != previous) HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    final canExplore = _hours.length > 1;

    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: OverheadPainter(_cache, _cursor)),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: PanoramaPainter(_cache)),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: OrbPainter(_cache, _cursor, _riseCurve),
            ),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: CloudPainter(_cache)),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: FallPainter(_cache, _fall, _riseCurve)),
          ),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: GroundPainter(_cache, _riseCurve)),
          ),
        ),
        if (canExplore) ...[
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: AxisPainter(
                  _cache,
                  _cursor,
                  _riseCurve,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.6),
                  words: words,
                ),
              ),
            ),
          ),
          Positioned.fill(
            top: null,
            child: SizedBox(
              height: Terrain.landHeight,
              child: _buildExplorer(words),
            ),
          ),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: widget.minHeight,
            minWidth: double.infinity,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              max(28, MediaQuery.paddingOf(context).left + 12),
              MediaQuery.paddingOf(context).top + 20,
              max(28, MediaQuery.paddingOf(context).right + 12),
              Terrain.landHeight,
            ),
            child: ValueListenableBuilder(
              valueListenable: _hour,
              builder: (context, hour, _) => _buildReadout(words, hour),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExplorer(Words words) {
    return ValueListenableBuilder(
      valueListenable: _hour,
      builder: (context, hour, child) {
        String describe(int i) => [
          i == 0 ? 'Now' : words.moment(_hours[i].time, _hours.first.time),
          degrees(_hours[i].temperature),
          _hours[i].label,
        ].join(', ');

        final last = _hours.length - 1;
        return Semantics(
          container: true,
          slider: true,
          label: 'Weather by hour',
          value: describe(hour),
          increasedValue: hour < last ? describe(hour + 1) : null,
          decreasedValue: hour > 0 ? describe(hour - 1) : null,
          onIncrease: hour < last ? () => _glideToHour(hour + 1) : null,
          onDecrease: hour > 0 ? () => _glideToHour(hour - 1) : null,
          child: child,
        );
      },
      // As wide as the scene, so positions in it are positions in the scene.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp:
            (details) => _glideToHour(
              _cache.at(context.size!).hourAt(details.localPosition.dx).round(),
            ),
        onHorizontalDragStart: (details) => _follow(details.localPosition),
        onHorizontalDragUpdate: (details) => _follow(details.localPosition),
      ),
    );
  }

  Widget _buildReadout(Words words, int index) {
    final hour = _hours[index];
    String detailsOf(int i) {
      if (i > 0) return words.details(_hours[i]);
      return [
        if (_hours[i].feelsLike case final feelsLike?)
          'Feels like ${degrees(feelsLike)}.',
        if (_hours.length > 1) words.comingUp(_hours),
      ].join(' ');
    }

    final conditionStyle = mona(28, weight: 600, height: 1.15);
    final detailsStyle = mona(17, weight: 460, height: 1.4);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            widget.weather.city,
            style: mona(22, weight: 640, height: 1.2),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                index == 0 ? 'Now' : words.moment(hour.time, _hours.first.time),
                style: mona(16, weight: 460, height: 1.4),
              ),
            ),
            // Keeps its place, so that nothing moves when it appears.
            if (_hours.length > 1)
              Visibility(
                visible: index != 0,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: _BackToNow(onPressed: () => _glideToHour(0)),
              ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            degrees(hour.temperature),
            // Already far bigger than any text setting asks for.
            textScaler: TextScaler.noScaling,
            style: mona(124, weight: 380, width: 116, height: 1.05),
          ),
        ),
        _Steady(
          text: hour.label,
          others: _hours.map((hour) => hour.label),
          style: conditionStyle,
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: _Steady(
            text: detailsOf(index),
            others: [for (var i = 0; i < _hours.length; i++) detailsOf(i)],
            style: detailsStyle,
          ),
        ),
        // Clouds and the glow of the sun reach up to here.
        const SizedBox(height: 40),
      ],
    );
  }
}

class _BackToNow extends StatelessWidget {
  final VoidCallback onPressed;

  const _BackToNow({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    const label = 'Back to now';
    const background = Color(0x33000000);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Leaves room for the place name when text is large.
    if (MediaQuery.sizeOf(context).width < 340 * scale) {
      return IconButton(
        style: IconButton.styleFrom(
          backgroundColor: background,
          foregroundColor: NimbusColors.frost,
        ),
        tooltip: label,
        onPressed: onPressed,
        icon: const Icon(Icons.undo),
      );
    }
    return TextButton(
      style: TextButton.styleFrom(backgroundColor: background),
      onPressed: onPressed,
      child: const Text(label),
    );
  }
}

/// Text that takes the space of the longest text it may show, so that the
/// landscape doesn't jump while someone drags along it.
class _Steady extends StatelessWidget {
  final String text;
  final Iterable<String> others;
  final TextStyle style;

  const _Steady({
    required this.text,
    required this.others,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final longest = others.reduce((a, b) => b.length > a.length ? b : a);
    return Stack(
      children: [
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text(longest, style: style)),
        ),
        Text(text, style: style),
      ],
    );
  }
}
