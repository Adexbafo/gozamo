import 'package:flutter/material.dart';

import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/app_shell.dart';

void main() => runApp(const GoZaMoApp());

class GoZaMoApp extends StatefulWidget {
  const GoZaMoApp({super.key, this.state});

  final AppState? state;

  @override
  State<GoZaMoApp> createState() => _GoZaMoAppState();
}

class _GoZaMoAppState extends State<GoZaMoApp> {
  late final AppState _state;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.state == null;
    _state = widget.state ?? AppState();
    _state.ensureClaimsLoaded();
  }

  @override
  void dispose() {
    if (_ownsState) {
      _state.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: _state,
      child: MaterialApp(
        title: 'GoZaMo',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const AppShell(),
      ),
    );
  }
}
