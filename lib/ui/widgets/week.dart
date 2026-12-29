import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nimbus/models/forecast.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/widgets/weather_glyph.dart';
import 'package:nimbus/ui/words.dart';

/// Seven days on one temperature scale. A day opens to show the rest.
class Week extends StatefulWidget {
  final List<Forecast> days;

  /// The date shown as "Today".
  final DateTime today;

  const Week({super.key, required this.days, required this.today});

  @override
  State<Week> createState() => _WeekState();
}

class _WeekState extends State<Week> {
  DateTime? _open;

  @override
  Widget build(BuildContext context) {
    final coldest = widget.days.map((day) => day.tMin).reduce(min);
    final warmest = widget.days.map((day) => day.tMax).reduce(max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in widget.days)
          _Day(
            day: day,
            isToday: DateUtils.isSameDay(day.day, widget.today),
            coldest: coldest,
            warmest: warmest,
            isOpen: _open == day.day,
            onTap:
                () => setState(() => _open = _open == day.day ? null : day.day),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  final Forecast day;
  final bool isToday, isOpen;
  final double coldest, warmest;
  final VoidCallback onTap;

  const _Day({
    required this.day,
    required this.isToday,
    required this.isOpen,
    required this.coldest,
    required this.warmest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = isToday ? 'Today' : DateFormat('EEEE').format(day.day);
    final chance = day.precipitationChance ?? 0;
    final fall = fallWord(day.sky, day.tMax);
    final still = prefersStillness(context);

    return Semantics(
      container: true,
      button: true,
      expanded: isOpen,
      label: [
        name,
        day.conditionLabel,
        'low ${degrees(day.tMin)}',
        'high ${degrees(day.tMax)}',
        if (chance > 0) '$chance% chance of $fall',
        if (isOpen) ..._details(fall),
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(1);
                  // Large text gets a second line rather than smaller text.
                  final isTight = constraints.maxWidth < 290 * scale;
                  final range = _buildRange(scale);
                  final title = Text(
                    isTight ? name : (isToday ? name : name.substring(0, 3)),
                    style: mona(17, weight: 580),
                  );
                  final chanceText = Text(
                    chance >= 10 ? '$chance%' : '',
                    style: mona(14, weight: 560, color: NimbusColors.rain),
                  );
                  if (isTight) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: title),
                            WeatherGlyph(day.sky),
                            const SizedBox(width: 8),
                            chanceText,
                          ],
                        ),
                        const SizedBox(height: 4),
                        range,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: 62 * scale, child: title),
                      WeatherGlyph(day.sky),
                      const SizedBox(width: 8),
                      SizedBox(width: 44 * scale, child: chanceText),
                      Expanded(child: range),
                    ],
                  );
                },
              ),
              AnimatedSize(
                duration: Duration(milliseconds: still ? 1 : 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child:
                    isOpen
                        ? Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 6),
                          child: SizedBox(
                            width: double.infinity,
                            child: Text(
                              '${day.conditionLabel}. ${_details(fall).join('. ')}.',
                              style: mona(
                                15,
                                height: 1.45,
                                color: NimbusColors.lichen,
                              ),
                            ),
                          ),
                        )
                        : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _details(String fall) => [
    if (day.precipitation > 0)
      // The amount is of water, about a tenth of the depth of the snow.
      '${_short(day.precipitation)} mm of ${fall == 'snow' ? 'melted snow' : fall}'
    else
      'No $fall',
    'Wind up to ${day.maxWind.round()} km/h',
    if (day.uvMax case final uv?) 'UV index up to ${uv.round()}',
  ];

  static String _short(double value) =>
      value >= 10 ? '${value.round()}' : value.toStringAsFixed(1);

  Widget _buildRange(double scale) {
    return Row(
      children: [
        SizedBox(
          width: 38 * scale,
          child: Text(
            degrees(day.tMin),
            textAlign: TextAlign.right,
            style: mona(16, weight: 460, color: NimbusColors.lichen),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CustomPaint(
            size: const Size.fromHeight(8),
            painter: _RangePainter(
              low: day.tMin,
              high: day.tMax,
              coldest: coldest,
              warmest: warmest,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 38 * scale,
          child: Text(
            degrees(day.tMax),
            textAlign: TextAlign.right,
            style: mona(16, weight: 620),
          ),
        ),
      ],
    );
  }
}

/// A day's temperatures on the week's scale, coloured by how warm they are.
class _RangePainter extends CustomPainter {
  final double low, high, coldest, warmest;

  const _RangePainter({
    required this.low,
    required this.high,
    required this.coldest,
    required this.warmest,
  });

  static const _colors = [
    (-10.0, NimbusColors.frost),
    (5.0, NimbusColors.rain),
    (20.0, NimbusColors.sun),
    (35.0, NimbusColors.dusk),
  ];

  static Color colorOf(double temperature) {
    if (temperature <= _colors.first.$1) return _colors.first.$2;
    for (var i = 1; i < _colors.length; i++) {
      final (end, color) = _colors[i];
      if (temperature > end) continue;
      final (start, previous) = _colors[i - 1];
      return Color.lerp(
        previous,
        color,
        (temperature - start) / (end - start),
      )!;
    }
    return _colors.last.$2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = NimbusColors.moss.withValues(alpha: 0.6),
    );
    final span = max(warmest - coldest, 1);
    var left = (low - coldest) / span * size.width;
    var right = (high - coldest) / span * size.width;
    if (right - left < size.height) {
      left = min(left, size.width - size.height);
      right = left + size.height;
    }
    final bar = Rect.fromLTRB(left, 0, right, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, radius),
      Paint()
        ..shader = LinearGradient(
          colors: [colorOf(low), colorOf((low + high) / 2), colorOf(high)],
        ).createShader(bar),
    );
  }

  @override
  bool shouldRepaint(_RangePainter old) =>
      old.low != low ||
      old.high != high ||
      old.coldest != coldest ||
      old.warmest != warmest;
}
