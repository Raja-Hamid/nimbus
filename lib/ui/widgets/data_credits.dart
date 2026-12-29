import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nimbus/ui/theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// The links that the weather services require wherever their data is shown.
class DataCredits extends StatelessWidget {
  /// Whether anything on screen comes from Open-Meteo.
  final bool hasForecast;

  const DataCredits({super.key, required this.hasForecast});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      children: [
        _buildLink(
          context,
          'Weather data provided by OpenWeather',
          'https://openweathermap.org/',
        ),
        if (hasForecast) ...[
          _buildLink(
            context,
            'Weather data by Open-Meteo.com',
            'https://open-meteo.com/',
          ),
          _buildLink(
            context,
            'CC BY 4.0',
            'https://creativecommons.org/licenses/by/4.0/',
          ),
        ],
      ],
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } on PlatformException {
      // For example, no browser is installed.
    }
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Couldn't open $url")));
  }

  Widget _buildLink(BuildContext context, String text, String url) {
    return TextButton(
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(48, 48),
      ),
      onPressed: () => _open(context, url),
      child: Text(
        text,
        style: mona(13, color: NimbusColors.lichen).copyWith(
          decoration: TextDecoration.underline,
          decorationColor: NimbusColors.lichen,
          decorationThickness: 0.5,
        ),
      ),
    );
  }
}
