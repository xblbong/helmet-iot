import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_state.dart';
import 'services/ble_service.dart';
import 'screens/login_screen.dart';
import 'screens/dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => BleService()),
        ChangeNotifierProvider(create: (_) => AppState()),
      ],
      child: const CooliraApp(),
    ),
  );
}

class CooliraApp extends StatelessWidget {
  const CooliraApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'COOLIRA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF06B6D4), // Cyan
        scaffoldBackgroundColor: const Color(0xFF0F172A), // Slate 900
        fontFamily: 'Inter',
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF06B6D4),
          secondary: Color(0xFF3B82F6),
          background: Color(0xFF0F172A),
          surface: Color(0xFF1E293B),
          error: Color(0xFFEF4444),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E293B),
          iconTheme: IconThemeData(color: Colors.white),
        ),
        sliderTheme: SliderThemeData(
          activeTrackColor: const Color(0xFF06B6D4),
          inactiveTrackColor: const Color(0xFF1E293B),
          thumbColor: const Color(0xFF06B6D4),
          overlayColor: const Color(0xFF06B6D4).withOpacity(0.2),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: MaterialStateProperty.resolveWith<Color>((states) {
            if (states.contains(MaterialState.selected)) {
              return const Color(0xFF06B6D4);
            }
            return const Color(0xFF64748B);
          }),
          trackColor: MaterialStateProperty.resolveWith<Color>((states) {
            if (states.contains(MaterialState.selected)) {
              return const Color(0xFF06B6D4).withOpacity(0.5);
            }
            return const Color(0xFF1E293B);
          }),
        ),
      ),
      // Auth Routing check
      home: Consumer<AppState>(
        builder: (context, appState, child) {
          if (appState.isLoggedIn) {
            return const DashboardScreen();
          } else {
            return const LoginScreen();
          }
        },
      ),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/dashboard': (context) => const DashboardScreen(),
      },
    );
  }
}
