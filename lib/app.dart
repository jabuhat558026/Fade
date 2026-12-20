import 'package:material_ui/material_ui.dart';

import 'core/theme/fade_theme.dart';
import 'features/auth/auth_gate.dart';

class FadeApp extends StatelessWidget {
  const FadeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fade',
      debugShowCheckedModeBanner: false,
      theme: FadeTheme.dark,
      home: const AuthGate(),
    );
  }
}
