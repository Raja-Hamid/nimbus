import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nimbus/bloc/weather_bloc.dart';
import 'package:nimbus/ui/screens/weather_screen.dart';
import 'package:nimbus/ui/theme.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Mona Sans',
    ], await rootBundle.loadString('assets/fonts/MonaSans-OFL.txt'));
  });
  // Android 14 and older would put a black bar behind the navigation.
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => WeatherBloc()..add(FetchWeather()),
      child: MaterialApp(
        title: 'Nimbus',
        debugShowCheckedModeBanner: false,
        theme: nimbusTheme,
        builder:
            (context, child) => AnnotatedRegion(
              value: SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarContrastEnforced: false,
              ),
              child: child!,
            ),
        home: const WeatherScreen(),
      ),
    );
  }
}
