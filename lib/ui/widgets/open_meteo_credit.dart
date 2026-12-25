import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Open-Meteo's licence requires these links next to its data.
class OpenMeteoCredit extends StatelessWidget {
  const OpenMeteoCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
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
      onPressed: () => _open(context, url),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white70,
          fontSize: 12,
          decoration: TextDecoration.underline,
          decorationColor: Colors.white70,
        ),
      ),
    );
  }
}
