import 'dart:math';

import 'package:flutter/material.dart';
import 'package:nimbus/models/weather.dart';
import 'package:nimbus/ui/landscape/landscape.dart';
import 'package:nimbus/ui/landscape/terrain.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:nimbus/ui/widgets/conditions.dart';
import 'package:nimbus/ui/widgets/data_credits.dart';
import 'package:nimbus/ui/widgets/week.dart';
import 'package:nimbus/ui/words.dart';

/// The landscape, with the week and today's conditions in the ground below.
class WeatherView extends StatefulWidget {
  final Weather weather;
  final bool isRefreshing;
  final VoidCallback onRefresh;

  const WeatherView({
    super.key,
    required this.weather,
    required this.isRefreshing,
    required this.onRefresh,
  });

  @override
  State<WeatherView> createState() => _WeatherViewState();
}

class _WeatherViewState extends State<WeatherView> {
  final _scroll = ScrollController();
  final _landscape = GlobalKey();
  late final _overhead = ValueNotifier(_overheadNow());

  final _isSkyInView = ValueNotifier(true);

  /// How much of the top bar is needed for what has scrolled under it.
  final _topBar = ValueNotifier(_TopBar.none);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(WeatherView old) {
    super.didUpdateWidget(old);
    if (old.weather != widget.weather) _overhead.value = _overheadNow();
  }

  Color _overheadNow() =>
      Terrain(widget.weather, const Size(400, 600)).overheadAt(0);

  void _onScroll() {
    final statusBar = MediaQuery.paddingOf(context).top;
    final scene = _landscape.currentContext!.size!.height;
    final sky = scene - Terrain.landHeight - statusBar;
    // The summary covers a little more than the status bar.
    _isSkyInView.value =
        _scroll.offset < scene - Terrain.lowestGround - statusBar - 40;
    _topBar.value = switch (_scroll.offset) {
      <= 0 => _TopBar.none,
      final offset when offset < sky + 100 => _TopBar.sky,
      _ => _TopBar.summary,
    };
  }

  @override
  void dispose() {
    _topBar.dispose();
    _isSkyInView.dispose();
    _overhead.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = widget.weather;
    final screen = MediaQuery.sizeOf(context);
    final bars = MediaQuery.paddingOf(context);

    return Stack(
      children: [
        // Shows through when the content is pulled past its top.
        Positioned.fill(bottom: screen.height / 2, child: _Overhead(_overhead)),
        SingleChildScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          child: ColoredBox(
            color: NimbusColors.pine,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Landscape(
                  key: _landscape,
                  weather: weather,
                  overhead: _overhead,
                  isSkyInView: _isSkyInView,
                  // Leaves the first days of the week in view.
                  minHeight: min(screen.height * 0.72, 680),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    max(16, bars.left),
                    20,
                    max(16, bars.right),
                    bars.bottom + 16,
                  ),
                  child: _buildGround(context),
                ),
              ],
            ),
          ),
        ),
        // Keeps scrolled content from running into the clock.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder(
            valueListenable: _topBar,
            builder: (context, topBar, _) => _buildTopBar(topBar, bars),
          ),
        ),
      ],
    );
  }

  Widget _buildTopBar(_TopBar topBar, EdgeInsets bars) {
    return Stack(
      children: [
        if (topBar != _TopBar.none)
          SizedBox(
            height: bars.top,
            width: double.infinity,
            child: _Overhead(_overhead),
          ),
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: topBar == _TopBar.summary ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: ExcludeSemantics(
              child: Container(
                color: NimbusColors.pine,
                padding: EdgeInsets.fromLTRB(
                  max(28, bars.left + 12),
                  bars.top + 8,
                  max(28, bars.right + 12),
                  12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.weather.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: mona(17, weight: 620),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      degrees(widget.weather.now.temperature),
                      style: mona(17, weight: 620),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGround(BuildContext context) {
    final weather = widget.weather;
    final week = _Section(
      title: weather.hasForecast ? 'This week' : 'No forecast right now',
      child:
          weather.hasForecast
              ? Week(days: weather.days, today: weather.now.time)
              : _buildMissingForecast(),
    );
    final conditions = _Section(
      title: 'Today',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Conditions(weather),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (MediaQuery.sizeOf(context).width >= 720)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: week),
              const SizedBox(width: 32),
              Expanded(flex: 2, child: conditions),
            ],
          )
        else ...[
          week,
          const SizedBox(height: 32),
          conditions,
        ],
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Updated at ${Words.of(context).time(weather.loadedAt)}',
            style: mona(13, color: NimbusColors.lichen),
          ),
        ),
        DataCredits(hasForecast: weather.hasForecast),
      ],
    );
  }

  Widget _buildMissingForecast() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "The forecast didn't load, so only the current weather is shown.",
            style: mona(16, height: 1.45, color: NimbusColors.lichen),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: widget.isRefreshing ? null : widget.onRefresh,
            child: Text(widget.isRefreshing ? 'Loading' : 'Load forecast'),
          ),
        ],
      ),
    );
  }
}

enum _TopBar { none, sky, summary }

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: mona(22, weight: 640, width: 108, height: 1.25),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// The colour high in the landscape's sky.
class _Overhead extends StatelessWidget {
  final ValueNotifier<Color> color;

  const _Overhead(this.color);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: color,
    builder: (context, color, _) => ColoredBox(color: color),
  );
}
