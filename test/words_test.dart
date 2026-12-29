import 'package:flutter_test/flutter_test.dart';
import 'package:nimbus/models/hour.dart';
import 'package:nimbus/models/sky.dart';
import 'package:nimbus/ui/words.dart';

void main() {
  const words = Words(use24Hour: true);

  /// One hour per entry, starting at noon.
  List<Hour> hours(List<(double, Sky, int?)> entries) => [
    for (final (i, (temperature, sky, chance)) in entries.indexed)
      Hour(
        time: DateTime.utc(2026, 12, 24, 12 + i),
        temperature: temperature,
        feelsLike: temperature - 1,
        precipitation: sky.isWet ? 1 : 0,
        precipitationChance: chance,
        cloudCover: 0,
        isDay: true,
        sky: sky,
        label: '',
      ),
  ];

  test('says what is coming up', () {
    const dry = (10.0, Sky.clear, 0);
    for (final (entries, expected) in [
      ([dry, dry, (9.0, Sky.rain, 80)], 'Rain expected around 14:00.'),
      ([dry, dry, (9.0, Sky.snow, 40)], 'Snow possible around 14:00.'),
      // Cloudy by its code, but with a high chance.
      ([dry, dry, (9.0, Sky.cloudy, 70)], 'Rain possible around 14:00.'),
      (
        [(9.0, Sky.rain, null), (9.0, Sky.cloudy, 70), dry],
        'Rain until around 14:00.',
      ),
      // Not dry enough to say so.
      ([dry, (4.0, Sky.cloudy, 40)], 'Falling to 4° around 13:00.'),
      // Today's warmth comes before tonight's cold.
      (
        [dry, (18.0, Sky.clear, 0), (3.0, Sky.clear, 0)],
        'Dry, rising to 18° around 13:00.',
      ),
      (
        [for (var i = 0; i < 24; i++) dry, (9.0, Sky.rain, 80)],
        'Rain expected around 12:00 tomorrow.',
      ),
      // Too unlikely to mention.
      ([dry, (4.0, Sky.rain, 10)], 'Dry, falling to 4° around 13:00.'),
      ([dry, (14.0, Sky.clear, 0)], 'Dry, rising to 14° around 13:00.'),
      ([dry, dry, dry], 'Dry, staying around 10°.'),
      ([(9.0, Sky.rain, null), dry], 'Rain until around 13:00.'),
      (
        [(9.0, Sky.thunder, null), (9.0, Sky.rain, 90)],
        'Wet for the next 24 hours.',
      ),
      (
        [(9.0, Sky.snow, null), (9.0, Sky.snow, 90)],
        'Snow for the next 24 hours.',
      ),
    ]) {
      expect(words.comingUp(hours(entries)), expected);
    }
  });

  test('describes an hour', () {
    String details(Sky sky, int? chance) =>
        words.details(hours([(5, sky, chance)]).single);
    expect(details(Sky.rain, 70), 'Feels like 4°. 70% chance of rain.');
    expect(details(Sky.snow, 70), 'Feels like 4°. 70% chance of snow.');
    expect(details(Sky.clear, 3), 'Feels like 4°. Rain unlikely.');
    expect(details(Sky.clear, null), 'Feels like 4°.');
    expect(details(Sky.rain, 5), 'Feels like 4°. 5% chance of rain.');
    expect(
      words.details(hours([(-5, Sky.cloudy, 40)]).single),
      'Feels like −6°. 40% chance of snow.',
    );
  });

  test('writes temperatures and winds', () {
    expect([-0.4, 0.4, -3.6, 21.5].map(degrees), ['0°', '0°', '−4°', '22°']);
    expect([0.0, 350.0, 45.0, 200.0].map(windOrigin), [
      'North',
      'North',
      'North-east',
      'South',
    ]);
  });
}
