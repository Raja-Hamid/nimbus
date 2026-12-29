import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';

/// Puts times and weather into words, in the device's 12- or 24-hour format.
class Words {
  final bool use24Hour;

  const Words({required this.use24Hour});

  factory Words.of(BuildContext context) =>
      Words(use24Hour: MediaQuery.alwaysUse24HourFormatOf(context));

  String time(DateTime time) =>
      (use24Hour ? DateFormat.Hm() : DateFormat.jm()).format(time);

  String hour(DateTime time) =>
      (use24Hour ? DateFormat.Hm() : DateFormat('h\u00A0a')).format(time);

  /// When [time] is, seen from [now]: "Today at 9 PM".
  String moment(DateTime time, DateTime now) =>
      '${time.day == now.day ? 'Today' : 'Tomorrow'} at ${hour(time)}';

  /// The one thing worth knowing about the hours after now.
  String comingUp(List<Hour> hours) {
    final now = hours.first;
    final next = hours.skip(1).toList();
    // The last hour is a full day away, so its time alone would read as now.
    String when(Hour hour) =>
        '${this.hour(hour.time)}'
        '${hour.time.hour == now.time.hour ? ' tomorrow' : ''}';
    // The forecast can give a high chance of rain for an hour it calls cloudy.
    bool isLikelyWet(Hour hour) =>
        hour.isWet || (hour.precipitationChance ?? 0) >= 50;

    if (now.sky.isWet) {
      final dry = next.indexWhere((hour) => !isLikelyWet(hour));
      if (dry >= 0) return '${_fallName(now)} until around ${when(next[dry])}.';
      // It may change from one kind to another in that time.
      final isSame = next.every((hour) => hour.sky == now.sky);
      return '${isSame ? _fallName(now) : 'Wet'} for the next 24 hours.';
    }
    for (final hour in next) {
      if (!isLikelyWet(hour)) continue;
      final isExpected = hour.isWet && (hour.precipitationChance ?? 100) >= 60;
      return '${_fallName(hour)} ${isExpected ? 'expected' : 'possible'} '
          'around ${when(hour)}.';
    }

    // Whichever comes first: warming up today matters more than tonight's low.
    final warmest = next.reduce(
      (a, b) => b.temperature > a.temperature ? b : a,
    );
    final coldest = next.reduce(
      (a, b) => b.temperature < a.temperature ? b : a,
    );
    final change =
        next
            .where((hour) => hour == warmest || hour == coldest)
            .where((hour) => (hour.temperature - now.temperature).abs() >= 1)
            .firstOrNull;
    final sentence = switch (change) {
      null => 'staying around ${degrees(now.temperature)}.',
      _ =>
        '${change.temperature > now.temperature ? 'rising' : 'falling'} to '
            '${degrees(change.temperature)} around ${when(change)}.',
    };
    return next.every((hour) => (hour.precipitationChance ?? 0) < 30)
        ? 'Dry, $sentence'
        : _capitalized(sentence);
  }

  /// Details of an hour other than now.
  String details(Hour hour) => <String?>[
    if (hour.feelsLike case final feelsLike?)
      'Feels like ${degrees(feelsLike)}.',
    switch (hour.precipitationChance) {
      null => null,
      < 10 when !hour.sky.isWet =>
        '${_capitalized(fallWord(hour.sky, hour.temperature))} unlikely.',
      final chance =>
        '$chance% chance of ${fallWord(hour.sky, hour.temperature)}.',
    },
  ].nonNulls.join(' ');

  static String _fallName(Hour hour) =>
      hour.sky == Sky.thunder
          ? 'Thunderstorms'
          : _capitalized(fallWord(hour.sky, hour.temperature));
}

String _capitalized(String text) => text[0].toUpperCase() + text.substring(1);

/// What would fall from [sky]: "rain" or "snow".
String fallWord(Sky sky, double temperature) =>
    sky == Sky.snow || (!sky.isWet && temperature <= 0) ? 'snow' : 'rain';

/// Never split across lines, not even after the slash.
String windSpeed(double speed) => '${speed.round()}\u00A0km/\u2060h';

/// Without a minus sign on zero.
String degrees(double temperature) {
  final rounded = temperature.round();
  return '${rounded < 0 ? '−${-rounded}' : rounded}°';
}

/// Where a wind from [direction] comes from.
String windOrigin(double direction) {
  const names = [
    'North',
    'North-east',
    'East',
    'South-east',
    'South',
    'South-west',
    'West',
    'North-west',
  ];
  return names[(direction / 45).round() % 8];
}
