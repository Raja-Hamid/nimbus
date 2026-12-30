import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/services/load_failure.dart';
import 'package:nimbus/ui/landscape/landscape.dart';
import 'package:nimbus/ui/landscape/terrain.dart';
import 'package:nimbus/ui/widgets/data_credits.dart';

import 'support.dart';

void main() {
  late Fakes fakes;
  setUpAll(loadFonts);
  setUp(() => fakes = Fakes());

  final offline = LoadFailure.connection.title;

  /// A point [share] of the way through the coming 24 hours.
  Offset onLandscape(WidgetTester tester, double share) {
    final scene = tester.getRect(find.byType(Landscape));
    return Offset(
      28 + (scene.width - 56) * share,
      scene.bottom - Terrain.landHeight / 2,
    );
  }

  testWidgets(
    'retry and pull-to-refresh both work',
    (tester) => fakes.run(() async {
      setScreen(tester);
      final working = fakes.weather;
      fakes.weather = (_) async => throw http.ClientException('raw detail');
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text(offline), findsOneWidget);
      expect(find.textContaining('raw detail'), findsNothing);
      expect(find.text('Open settings'), findsNothing);

      final attempts = fakes.sentTo(openWeather).length;
      await tester.fling(find.text(offline), const Offset(0, 400), 1000);
      await settle(tester);
      expect(fakes.sentTo(openWeather), hasLength(attempts + 1));

      fakes.weather = working;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('Islamabad').hitTestable(), findsOneWidget);

      fakes.weather = (_) async => throw http.ClientException('');
      await tester.fling(
        find.text('Broken clouds').last,
        const Offset(0, 500),
        1000,
      );
      await settle(tester);
      expect(find.text('Islamabad').hitTestable(), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.textContaining(offline),
        ),
        findsOneWidget,
      );
      expect(find.byType(RefreshProgressIndicator), findsNothing);
      await close(tester);
    }),
  );

  testWidgets(
    'says what it is doing while loading',
    (tester) => fakes.run(() async {
      setScreen(tester);
      final reply = Completer<http.Response>();
      fakes.weather = (_) => reply.future;
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text('Finding the weather where you are'), findsOneWidget);
      reply.complete(http.Response(jsonEncode(weatherJson()), 200));
      await settle(tester);
      expect(find.text('Finding the weather where you are'), findsNothing);
      await close(tester);
    }),
  );

  testWidgets(
    'offers settings when location is blocked',
    (tester) => fakes.run(() async {
      setScreen(tester, size: const Size(320, 568), textScale: 2);
      fakes.location.permission = LocationPermission.deniedForever;
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      await tester.ensureVisible(find.text('Open settings'));
      await settle(tester);
      await tester.tap(find.text('Open settings'));
      expect(fakes.location.settingsOpened, 1);
      await close(tester);
    }),
  );

  testWidgets(
    'the landscape shows other hours',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(
        find.text('Feels like 15°. Rain expected around 6\u00A0PM.'),
        findsWidgets,
      );
      final height = tester.getSize(find.byType(Landscape)).height;

      // Five hours after 3 PM.
      await tester.tapAt(onLandscape(tester, 5 / 24));
      await settle(tester);
      expect(find.text('Today at 8\u00A0PM'), findsOneWidget);
      expect(find.text('12°').hitTestable(), findsWidgets);
      expect(find.text('Feels like 10°. 78% chance of rain.'), findsOneWidget);

      final drag = await tester.startGesture(onLandscape(tester, 5 / 24));
      await drag.moveTo(onLandscape(tester, 10 / 24));
      await drag.moveTo(onLandscape(tester, 15 / 24));
      await drag.up();
      await settle(tester);
      expect(find.text('Tomorrow at 6\u00A0AM'), findsOneWidget);
      expect(tester.getSize(find.byType(Landscape)).height, height);

      await tester.tap(find.text('Back to now'));
      await settle(tester);
      expect(find.text('Tomorrow at 6\u00A0AM'), findsNothing);
      await close(tester);
    }),
  );

  testWidgets(
    'screen readers can step through the hours',
    (tester) => fakes.run(() async {
      final semantics = tester.ensureSemantics();
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      final slider = find.semantics.byLabel('Weather by hour');
      expect(
        slider,
        matchesSemantics(
          label: 'Weather by hour',
          value: 'Now, 17°, Broken clouds',
          increasedValue: 'Today at 4\u00A0PM, 16°, Overcast',
          isSlider: true,
          hasIncreaseAction: true,
        ),
      );
      tester.semantics.increase(slider);
      await settle(tester);
      expect(
        slider.evaluate().single.value,
        'Today at 4\u00A0PM, 16°, Overcast',
      );
      expect(find.bySemanticsLabel(RegExp('^Today, Drizzle')), findsOneWidget);
      await close(tester);
      semantics.dispose();
    }),
  );

  testWidgets(
    'uses the 24-hour clock when the device does',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(
        app(
          Builder(
            builder:
                (context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(alwaysUse24HourFormat: true),
                  child: weatherScreen(),
                ),
          ),
        ),
      );
      await settle(tester);
      expect(
        find.text('Feels like 15°. Rain expected around 18:00.'),
        findsWidgets,
      );
      expect(find.text('17:05'), findsOneWidget);
      await close(tester);
    }),
  );

  testWidgets(
    'a day opens and closes',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      final details = find.text(
        'Light rain. 7.4 mm of rain. Wind up to 26\u00A0km/\u2060h. '
        'UV index up to 1.',
      );
      await tester.ensureVisible(find.text('Sat'));
      await settle(tester);
      expect(details, findsNothing);
      await tester.tap(find.text('Sat'));
      await settle(tester);
      expect(details, findsOneWidget);
      await tester.tap(find.text('Sat'));
      await settle(tester);
      expect(details, findsNothing);
      await close(tester);
    }),
  );

  testWidgets(
    'shows the current weather without a forecast',
    (tester) => fakes.run(() async {
      setScreen(tester);
      final working = fakes.forecast;
      fakes.forecast = (_) async => http.Response('', 500);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text('Broken clouds'), findsWidgets);
      expect(find.text('No forecast right now'), findsOneWidget);
      expect(find.textContaining('OpenWeather'), findsOneWidget);
      expect(find.textContaining('Open-Meteo'), findsNothing);

      fakes.forecast = working;
      await tester.ensureVisible(find.text('Load forecast'));
      await tester.tap(find.text('Load forecast'));
      await settle(tester);
      expect(find.text('This week'), findsOneWidget);
      expect(find.textContaining('OpenWeather'), findsOneWidget);
      expect(find.textContaining('Open-Meteo'), findsOneWidget);
      await close(tester);
    }),
  );

  testWidgets(
    'links are easy to tap and report failure',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      await tester.ensureVisible(find.text('CC BY 4.0'));
      await settle(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await tester.tap(find.text('CC BY 4.0'));
      await settle(tester);
      expect(fakes.links.opened.single, contains('creativecommons.org'));
      expect(find.byType(SnackBar), findsNothing);

      fakes.links.hasBrowser = false;
      await tester.tap(find.text('CC BY 4.0'));
      await settle(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      await close(tester);
    }),
  );

  testWidgets(
    'nothing moves when animations are off',
    (tester) => fakes.run(() async {
      setScreen(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpWidget(app(weatherScreen()));
      // Would time out if the rain kept falling.
      await tester.pumpAndSettle();
      await tester.tapAt(onLandscape(tester, 5 / 24));
      await tester.pump();
      expect(find.text('Today at 8\u00A0PM'), findsOneWidget);
      await close(tester);
    }),
  );

  testWidgets(
    'a refresh returns to now',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      final working = fakes.forecast;
      for (final forecast in <Reply>[
        working,
        (_) async => http.Response('{}', 500),
      ]) {
        await tester.tapAt(onLandscape(tester, 5 / 24));
        await settle(tester);
        expect(find.text('Today at 8\u00A0PM'), findsOneWidget);
        fakes.forecast = forecast;
        tester
            .element(find.byType(Landscape))
            .read<WeatherBloc>()
            .add(FetchWeather());
        await settle(tester);
        expect(find.text('Today at 8\u00A0PM'), findsNothing);
      }
      await close(tester);
    }),
  );

  testWidgets(
    'the landscape follows a rotation',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      tester.view.physicalSize = const Size(915, 412);
      await settle(tester);
      // To the bottom of the screen, with the landscape above it.
      await Scrollable.ensureVisible(
        tester.element(find.text('This week')),
        alignment: 1,
      );
      await settle(tester);
      await tester.tapAt(onLandscape(tester, 0.5));
      await settle(tester);
      expect(find.text('Tomorrow at 3\u00A0AM'), findsOneWidget);
      await close(tester);
    }),
  );

  testWidgets(
    'rain falls only while it can be seen',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(tester.hasRunningAnimations, true);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
      await settle(tester);
      expect(tester.hasRunningAnimations, false);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
      await settle(tester);
      expect(tester.hasRunningAnimations, true);
      await close(tester);
    }),
  );

  for (final (name, features) in [
    ('Android', const FakeAccessibilityFeatures(disableAnimations: true)),
    ('iOS', const FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets(
      'nothing keeps moving with reduced motion on $name',
      (tester) => fakes.run(() async {
        setScreen(tester);
        tester.platformDispatcher.accessibilityFeaturesTestValue = features;
        await tester.pumpWidget(app(weatherScreen()));
        await settle(tester);
        expect(find.text('Islamabad').hitTestable(), findsOneWidget);
        expect(tester.hasRunningAnimations, false);
        await close(tester);
      }),
    );
  }

  testWidgets(
    'returning to the app refreshes old weather only',
    (tester) => fakes.run(() async {
      setScreen(tester);
      for (final (staleAfter, refreshes) in [
        (const Duration(minutes: 20), 0),
        (Duration.zero, 1),
      ]) {
        await tester.pumpWidget(app(weatherScreen(staleAfter: staleAfter)));
        await settle(tester);
        final before = fakes.sentTo(openWeather).length;
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await settle(tester);
        expect(fakes.sentTo(openWeather), hasLength(before + refreshes));
        await close(tester);
      }
    }),
  );

  // Flutter fails a test when anything overflows.
  group('fits', () {
    const sizes = {
      'phone': Size(412, 915),
      'iPhone': Size(402, 874),
      'narrow phone': Size(360, 640),
      'small phone': Size(320, 568),
      'landscape': Size(915, 412),
      'tablet': Size(800, 1280),
    };
    for (final MapEntry(key: name, value: size) in sizes.entries) {
      final bottomBar = name == 'iPhone' ? 34.0 : 48.0;
      for (final textScale in [1.0, 1.3, 2.0]) {
        testWidgets(
          '$name at ${textScale}x text',
          (tester) => fakes.run(() async {
            setScreen(
              tester,
              size: size,
              textScale: textScale,
              navigationBar: bottomBar,
            );
            await tester.pumpWidget(app(weatherScreen()));
            await settle(tester);
            expect(
              tester.getRect(find.text('Islamabad').hitTestable()).top,
              greaterThanOrEqualTo(24),
            );
            if ({'phone', 'iPhone'}.contains(name) && textScale == 1) {
              // Shows that there is more below.
              expect(find.text('Today').hitTestable(), findsOneWidget);
            }
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -5000),
            );
            await settle(tester);
            expect(find.text('CC BY 4.0').hitTestable(), findsOneWidget);
            expect(
              tester.getRect(find.byType(DataCredits)).bottom,
              lessThanOrEqualTo(size.height - bottomBar),
            );
            await close(tester);
          }),
        );
      }
    }
  });
}
