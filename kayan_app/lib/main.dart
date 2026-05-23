import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'theme/kayan_theme.dart';

void main() {
  runApp(const KayanApp());
}

class KayanApp extends StatelessWidget {
  const KayanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'مؤسسة كيان',
      theme: KayanTheme.light(),
      home: const HomeScreen(),
    );
  }
}
