import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/app_shell.dart';

void main() => runApp(const GoZaMoApp());

class GoZaMoApp extends StatelessWidget {
  const GoZaMoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GoZaMo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const AppShell(),
    );
  }
}
