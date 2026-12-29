import 'dart:math';
import 'dart:ui';

import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/weather.dart';

/// How high the sun or moon is through the day, from the known sunrises and
/// sunsets.
class SunPath {
  final List<({DateTime rise, DateTime set})> _days;

  SunPath(Weather weather)
    : _days = [
        for (final day in weather.days)
          if ((day.sunrise, day.sunset) case (final rise?, final set?))
            (rise: rise, set: set),
      ] {
    if (_days.isEmpty) {
      if ((weather.sunrise, weather.sunset) case (final rise?, final set?)) {
        _days.add((rise: rise, set: set));
      }
    }
  }

  /// From 1 when the sun is highest, through 0 at sunrise and sunset, to -1 in
  /// the middle of the night.
  double heightAt(DateTime time, {required bool isDay}) {
    if (_days.isEmpty) return isDay ? 0.5 : -0.5;
    const day = Duration(days: 1);
    DateTime? lastSet;
    for (final (:rise, :set) in _days) {
      if (time.isBefore(rise)) {
        final from = lastSet ?? set.subtract(day);
        if (time.isBefore(from)) {
          // In a northern summer, the sun can set after midnight.
          final yesterday = rise.subtract(day);
          if (isDay && lastSet == null && !time.isBefore(yesterday)) {
            return _arc(time, yesterday, from);
          }
          // Between days when the sun doesn't rise or set.
          return isDay ? 0.5 : -0.5;
        }
        return -_arc(time, from, rise);
      }
      if (!time.isAfter(set)) return _arc(time, rise, set);
      lastSet = set;
    }
    final nextRise = _days.last.rise.add(day);
    if (time.isAfter(nextRise)) return isDay ? 0.5 : -0.5;
    return -_arc(time, lastSet!, nextRise);
  }

  static double _arc(DateTime time, DateTime from, DateTime to) {
    final length = to.difference(from).inSeconds;
    if (length <= 0) return 0;
    final passed = time.difference(from).inSeconds / length;
    return sin(pi * passed.clamp(0.0, 1.0));
  }
}

/// The colours of the sky at one moment. [top] stays dark enough for white
/// text; [low] is the light near the horizon.
typedef SkyColors = ({Color top, Color low, Color cloud});

const _clear = <(double, SkyColors)>[
  (
    -0.45,
    (top: Color(0xFF0D1838), low: Color(0xFF27386B), cloud: Color(0xFF45527F)),
  ),
  (
    -0.12,
    (top: Color(0xFF1C2A5C), low: Color(0xFF7A5C92), cloud: Color(0xFF77719F)),
  ),
  (
    0.06,
    (top: Color(0xFF34507F), low: Color(0xFFF3A06F), cloud: Color(0xFFF7CDB0)),
  ),
  (
    0.3,
    (top: Color(0xFF2B66A3), low: Color(0xFFBFD9DE), cloud: Color(0xFFF4F3EC)),
  ),
  (
    0.7,
    (top: Color(0xFF1F67AD), low: Color(0xFF9FD3EE), cloud: Color(0xFFFFFFFF)),
  ),
];

const _grey = <(double, SkyColors)>[
  (
    -0.45,
    (top: Color(0xFF171E30), low: Color(0xFF2C374C), cloud: Color(0xFF49556B)),
  ),
  (
    -0.12,
    (top: Color(0xFF2A3448), low: Color(0xFF59627A), cloud: Color(0xFF727B90)),
  ),
  (
    0.06,
    (top: Color(0xFF435268), low: Color(0xFFA9A3A6), cloud: Color(0xFFC3BFC0)),
  ),
  (
    0.3,
    (top: Color(0xFF4C6072), low: Color(0xFFA7B8C0), cloud: Color(0xFFDDE4E6)),
  ),
  (
    0.7,
    (top: Color(0xFF506678), low: Color(0xFFB1C2CA), cloud: Color(0xFFE7EDEF)),
  ),
];

SkyColors _at(List<(double, SkyColors)> stops, double height) {
  if (height <= stops.first.$1) return stops.first.$2;
  for (var i = 1; i < stops.length; i++) {
    final (end, colors) = stops[i];
    if (height <= end) {
      final (start, previous) = stops[i - 1];
      return _mix(previous, colors, (height - start) / (end - start));
    }
  }
  return stops.last.$2;
}

SkyColors _mix(SkyColors a, SkyColors b, double t) => (
  top: Color.lerp(a.top, b.top, t)!,
  low: Color.lerp(a.low, b.low, t)!,
  cloud: Color.lerp(a.cloud, b.cloud, t)!,
);

SkyColors averageSky(List<SkyColors> skies) {
  var average = skies.first;
  for (var i = 1; i < skies.length; i++) {
    average = _mix(average, skies[i], 1 / (i + 1));
  }
  return average;
}

/// How overcast an hour looks, from 0 to 1.
double gloomOf(Hour hour) =>
    hour.isWet ? max(0.8, hour.cloudCover) : pow(hour.cloudCover, 2) * 0.85;

SkyColors skyColors(double sunHeight, double gloom) =>
    _mix(_at(_clear, sunHeight), _at(_grey, sunHeight), gloom);

/// How far the moon is through its cycle, from 0 at one new moon to 1 at the
/// next. Accurate to within a day, which is all the drawing can show.
double moonPhase(DateTime time) {
  final newMoon = DateTime.utc(2000, 1, 6, 18, 14);
  final days = time.toUtc().difference(newMoon).inMinutes / (24 * 60);
  return (days / 29.530588853) % 1;
}
