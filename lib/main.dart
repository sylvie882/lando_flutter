// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LandoApp());
}

class LandoApp extends StatelessWidget {
  const LandoApp({super.key, this.enableRemoteData = true});
  final bool enableRemoteData;

  static const primary = Color(0xFF004E9A);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lando',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: primary, primary: primary, secondary: const Color(0xFFD71920)),
        scaffoldBackgroundColor: const Color(0xFFF7F8F7),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF17221B),
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      home: HomeScreen(loadRemoteData: enableRemoteData),
    );
  }
}
