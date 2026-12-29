import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/landscape/sky_light.dart';

/// Turns the coming hours into positions and colours. Time runs from left to
/// right, and the ridge is as high as the temperature.
class Terrain {
  /// The height of the part of the scene below the text.
  static const landHeight = 300.0;

  /// Below the ridge, for the hours.
  static const _axisHeight = 44.0;

  /// The part of the scene below every hill.
  static const lowestGround = _axisHeight + 34;

  final Weather weather;
  final Size size;

  /// The space beside the first and last hour.
  final double side;
  final SunPath _sun;
  late final double _coldest, _span;

  /// The forecast alone, because a measured first hour could differ enough to
  /// look like a cliff.
  final List<double> _temperatures;

  Terrain(this.weather, this.size, {this.side = 28})
    : _sun = SunPath(weather),
      _temperatures = [
        weather.forecastTemperature ?? weather.now.temperature,
        for (final hour in weather.hours.skip(1)) hour.temperature,
      ] {
    final coldest = _temperatures.reduce(min);
    final warmest = _temperatures.reduce(max);
    // Without a minimum, a change of one degree would look like a mountain.
    _span = max(warmest - coldest, 8);
    _coldest = (warmest + coldest - _span) / 2;
  }

  List<Hour> get hours => weather.hours;

  /// Where the text ends and the landscape starts.
  double get landTop => size.height - landHeight;
  double get cloudBase => landTop + 74;
  double get axisTop => size.height - _axisHeight;

  double xOf(double hour) =>
      hours.length < 2
          ? size.width * 0.72
          : side + hour / (hours.length - 1) * (size.width - 2 * side);

  double hourAt(double x) =>
      ((x - side) / (size.width - 2 * side) * (hours.length - 1)).clamp(
        0,
        hours.length - 1,
      );

  double temperatureAt(double x) {
    if (hours.length < 2) return _temperatures.first;
    final hour = hourAt(x);
    final last = hours.length - 1;
    // Past the first and last hour, the land carries on the way it was going.
    final beyond = (x - xOf(hour)) / (xOf(1) - xOf(0));
    final slope =
        beyond < 0
            ? _temperatures[1] - _temperatures[0]
            : _temperatures[last] - _temperatures[last - 1];
    return _smooth(hour) + slope * beyond * 0.6;
  }

  double ridgeAt(double x, double rise) {
    if (hours.length < 2) {
      // Nothing to show, so just a gentle hill.
      return axisTop - 40 - 26 * rise * sin(pi * (0.15 + 0.8 * x / size.width));
    }
    final share = (temperatureAt(x) - _coldest) / _span;
    final valley = axisTop - 34;
    final peak = landTop + 142;
    final flat = axisTop - 50;
    return lerpDouble(flat, valley + (peak - valley) * share, rise);
  }

  Path ridge(double rise) {
    final path = Path()..moveTo(0, ridgeAt(0, rise));
    for (var x = 4.0; x < size.width + 4; x += 4) {
      path.lineTo(x, ridgeAt(x, rise));
    }
    return path;
  }

  double sunHeightAt(double hour) {
    final i = hour.floor();
    final time = hours[i].time.add(
      Duration(seconds: ((hour - i) * 3600).round()),
    );
    return _sun.heightAt(time, isDay: hours[i].isDay);
  }

  SkyColors colorsAt(double x) {
    final hour = hours.length < 2 ? 0.0 : hourAt(x);
    return skyColors(sunHeightAt(hour), _linear(hour, gloomOf));
  }

  /// The colour high in the sky at [hour].
  Color overheadAt(double hour) => colorsAt(xOf(hour)).top;

  double cloudCoverAt(double x) => _linear(
    hourAt(x),
    (h) => h.isWet ? max(h.cloudCover, 0.75) : h.cloudCover,
  );

  /// A gradient across the scene of one of the sky's colours. Each is mixed
  /// with its neighbours up to [blur] hours away, because a sunset as short as
  /// it is on this scale would be a stripe.
  LinearGradient across(
    Color Function(SkyColors) pick, {
    required double blur,
  }) {
    final hourSteps = _steps / max(1, hours.length - 1);
    final reach = (blur * hourSteps).round();
    return LinearGradient(
      colors: [
        for (var i = 0; i <= _steps; i++)
          pick(
            averageSky([
              for (var j = i - reach; j <= i + reach; j++)
                _panorama[j.clamp(0, _steps)],
            ]),
          ),
      ],
      stops: [for (var i = 0; i <= _steps; i++) i / _steps],
    );
  }

  // Close enough together to catch a sunset between two hours.
  static const _steps = 72;

  /// The sky's colours from left to right.
  late final List<SkyColors> _panorama = [
    for (var i = 0; i <= _steps; i++) colorsAt(size.width * i / _steps),
  ];

  double _linear(double hour, double Function(Hour) read) {
    final i = hour.floor();
    final next = min(i + 1, hours.length - 1);
    return lerpDouble(read(hours[i]), read(hours[next]), hour - i);
  }

  /// A curve through every hour, without the corners of straight lines.
  double _smooth(double hour) {
    double at(int i) => _temperatures[i.clamp(0, _temperatures.length - 1)];
    final i = hour.floor();
    final t = hour - i;
    final (a, b, c, d) = (at(i - 1), at(i), at(i + 1), at(i + 2));
    return b +
        t *
            (c -
                a +
                t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a))) /
            2;
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;
}
