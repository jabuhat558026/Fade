import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../dashboard/role_dashboard.dart';
import 'auth_screen.dart';
import 'auth_service.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }
        final user = snapshot.data;
        if (user == null) return const AuthScreen();
        return _ProfileGate(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({super.key, required this.user});

  final User user;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<AppUser> _profile;

  @override
  void initState() {
    super.initState();
    _profile = AuthService.instance.ensureProfile(widget.user);
  }

  void _retry() {
    setState(() {
      _profile = AuthService.instance.ensureProfile(widget.user);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }
        if (snapshot.hasError) {
          return _GateError(
            message: AuthService.errorMessage(snapshot.error!),
            onRetry: _retry,
          );
        }
        final profile = snapshot.data!;
        if (!profile.isActive || profile.role == AppRole.unknown) {
          return _GateError(
            message: 'This Fade account is not authorized to continue.',
            onRetry: AuthService.instance.signOut,
            actionLabel: 'Sign out',
          );
        }
        return RoleDashboard(profile: profile);
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: Color(0xFFD8B16A))),
    );
  }
}

class _GateError extends StatelessWidget {
  const _GateError({
    required this.message,
    required this.onRetry,
    this.actionLabel = 'Try again',
  });

  final String message;
  final VoidCallback onRetry;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 44,
                color: Color(0xFFD8B16A),
              ),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: onRetry, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}
