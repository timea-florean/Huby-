// lib/main.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'providers/sensor_provider.dart';
import 'providers/weather_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';
import 'services/notification_service.dart';
import 'services/mqtt_service.dart';
import 'theme/app_palette.dart';
import 'services/weather_mqtt_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hive must be initialized BEFORE SensorProvider()
  await Hive.initFlutter();
  await Hive.openBox('sensor_history');
  await Hive.openBox('user_settings');

  await NotificationService.init();

  final sensorProvider = SensorProvider();
  final weatherProvider = WeatherProvider();
  final themeProvider = AppThemeProvider();

  // OLD indoor hub MQTT connection — keep this
  final mqttService = MqttService(
    sensorProvider: sensorProvider,
    weatherProvider: weatherProvider,
  );

  // NEW weather station MQTT connection
  final weatherMqttService = WeatherMqttService(
    weatherProvider: weatherProvider,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: sensorProvider),
        ChangeNotifierProvider.value(value: weatherProvider),
        ChangeNotifierProvider.value(value: themeProvider),

        // OLD indoor service
        ChangeNotifierProvider.value(value: mqttService),

        // NEW weather service
        ChangeNotifierProvider.value(value: weatherMqttService),
      ],
      child: const SmartHubApp(),
    ),
  );

  // Start MQTT AFTER the app window opens
  Future.microtask(() {
    mqttService.connect();
    weatherMqttService.connect();

    weatherProvider.fetchMoonPhase();
    Timer.periodic(const Duration(hours: 6), (_) {
      weatherProvider.fetchMoonPhase();
    });
  });
}

class SmartHubApp extends StatelessWidget {
  const SmartHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<AppThemeProvider>();
    final theme = themeProvider.theme;
    final brightness =
    themeProvider.isLightMode ? Brightness.light : Brightness.dark;

    return MaterialApp(
      title: 'Huby',
      debugShowCheckedModeBanner: false,

      // Bigger text on phone for readability.
      // If some cards become too tight, change 1.08 to 1.05.
      builder: (context, child) {
        final media = MediaQuery.of(context);

        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              media.size.width < 700 ? 1.08 : 1.0,
            ),
          ),
          child: child!,
        );
      },

      theme: ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorScheme: ColorScheme(
          brightness: brightness,
          primary: theme.primary,
          onPrimary: themeProvider.isLightMode ? Colors.black : Colors.white,
          secondary: theme.secondary,
          onSecondary: themeProvider.isLightMode ? Colors.black : Colors.white,
          tertiary: theme.accent,
          onTertiary: themeProvider.isLightMode ? Colors.black : Colors.white,
          error: AppPalette.danger,
          onError: Colors.white,
          surface: theme.surface,
          onSurface: theme.textHigh,
        ),
        scaffoldBackgroundColor: theme.bg,
        cardColor: theme.surface,
        fontFamily: 'Roboto',
        textTheme: ThemeData(
          brightness: brightness,
        ).textTheme.apply(
          bodyColor: theme.textHigh,
          displayColor: theme.textHigh,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
