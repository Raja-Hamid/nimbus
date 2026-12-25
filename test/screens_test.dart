import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:nimbus/services/load_failure.dart';
import 'package:nimbus/ui/screens/forecast_screen.dart';
import 'package:nimbus/ui/widgets/open_meteo_credit.dart';

import 'support.dart';

void main() {
  late Fakes fakes;
  setUpAll(loadFonts);
  setUp(() => fakes = Fakes());

  final offline = LoadFailure.connection.message;

  testWidgets(
    'retry and pull-to-refresh both work',
    (tester) => fakes.run(() async {
      setScreen(tester);
      final working = fakes.weather;
      fakes.weather = (_) async => throw http.ClientException('');
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text(offline), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);

      final attempts = fakes.sentTo(openWeather).length;
      await tester.fling(find.text(offline), const Offset(0, 400), 1000);
      await settle(tester);
      expect(fakes.sentTo(openWeather), hasLength(attempts + 1));

      fakes.weather = working;
      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('Islamabad'), findsOneWidget);

      fakes.weather = (_) async => throw http.ClientException('');
      await tester.fling(find.text('Islamabad'), const Offset(0, 500), 1000);
      await settle(tester);
      expect(find.text('Islamabad'), findsOneWidget);
      expect(find.widgetWithText(SnackBar, offline), findsOneWidget);
      expect(find.byType(RefreshProgressIndicator), findsNothing);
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
      await tester.tap(find.text('Open settings'));
      expect(fakes.location.settingsOpened, 1);
      await close(tester);
    }),
  );

  testWidgets(
    'shows the daily range, or dashes without it',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text('18°C'), findsOneWidget);
      expect(find.text('9°C'), findsOneWidget);
      expect(find.byType(OpenMeteoCredit), findsOneWidget);
      await close(tester);

      fakes.forecast = (_) async => http.Response('', 500);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      expect(find.text('–'), findsNWidgets(2));
      expect(find.byType(OpenMeteoCredit), findsNothing);
      await close(tester);
    }),
  );

  testWidgets(
    'forecast is for the place on screen',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(weatherScreen()));
      await settle(tester);
      fakes.location.latitude = 24.8;
      fakes.weather = (_) async => throw http.ClientException('');
      await tester.fling(find.text('Islamabad'), const Offset(0, 500), 1000);
      await settle(tester);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);

      await tester.tap(find.text('View 7-Day Forecast'));
      await settle(tester);
      expect(
        fakes.sentTo(openMeteo).last.url.queryParameters['latitude'],
        '33.6',
      );
      await close(tester);
    }),
  );

  testWidgets(
    'links are easy to tap and report failure',
    (tester) => fakes.run(() async {
      setScreen(tester);
      await tester.pumpWidget(app(forecastScreen()));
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

  group('forecast can be left', () {
    for (final (name, Reply? reply) in [
      ('while loading', (_) => Completer<http.Response>().future),
      ('after an error', (_) async => throw http.ClientException('raw detail')),
      ('when shown', null),
    ]) {
      testWidgets(
        name,
        (tester) => fakes.run(() async {
          setScreen(tester);
          await tester.pumpWidget(app(weatherScreen()));
          await settle(tester);
          if (reply != null) fakes.forecast = reply;
          await tester.ensureVisible(find.text('View 7-Day Forecast'));
          await tester.tap(find.text('View 7-Day Forecast'));
          await settle(tester);
          expect(find.byType(ForecastScreen), findsOneWidget);
          expect(find.textContaining('raw detail'), findsNothing);

          await tester.tap(find.byType(BackButton));
          await settle(tester);
          expect(find.byType(ForecastScreen), findsNothing);
          await close(tester);
          await tester.pump(const Duration(seconds: 15));
        }),
      );
    }
  });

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
            if ({'phone', 'iPhone'}.contains(name) && textScale == 1) {
              final scrollable = tester.state<ScrollableState>(
                find.byType(Scrollable).first,
              );
              expect(scrollable.position.maxScrollExtent, 0);
            }
            // Content scrolls between the status bar and the screen edge, and
            // stops above the navigation bar.
            final scrollArea = tester.getRect(find.byType(Scrollable).first);
            expect(scrollArea.top, 24);
            expect(scrollArea.bottom, size.height);
            expect(
              tester.getRect(find.text('Islamabad')).top,
              greaterThanOrEqualTo(32),
            );
            await tester.drag(
              find.byType(Scrollable).first,
              const Offset(0, -2000),
            );
            await settle(tester);
            expect(
              tester.getRect(find.byType(ElevatedButton)).bottom,
              lessThanOrEqualTo(size.height - bottomBar),
            );
            await close(tester);

            await tester.pumpWidget(app(forecastScreen()));
            await settle(tester);
            expect(find.byType(OpenMeteoCredit).hitTestable(), findsOneWidget);
            expect(
              tester.getRect(find.byType(OpenMeteoCredit)).bottom,
              lessThanOrEqualTo(size.height - bottomBar),
            );
            await tester.scrollUntilVisible(
              find.text('Wed, Dec 30'),
              150,
              scrollable: find.byType(Scrollable).first,
            );
            await close(tester);
          }),
        );
      }
    }
  });
}
