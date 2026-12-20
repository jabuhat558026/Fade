import 'package:fade/features/auth/auth_service.dart';
import 'package:fade/features/auth/auth_validators.dart';
import 'package:fade/features/images/image_upload_field.dart';
import 'package:fade/core/theme/fade_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fade/widgets/fade_widgets.dart';

void main() {
  group('AuthValidators', () {
    test('rejects malformed or empty email addresses', () {
      expect(AuthValidators.email(''), isNotNull);
      expect(AuthValidators.email('not-an-email'), isNotNull);
      expect(AuthValidators.email('fade@example.com'), isNull);
    });

    test('requires a password of at least six characters', () {
      expect(AuthValidators.password(''), isNotNull);
      expect(AuthValidators.password('short'), isNotNull);
      expect(AuthValidators.password('fade123'), isNull);
    });
  });

  test('explains how to resolve Google account provider conflicts', () {
    final message = AuthService.errorMessage(
      FirebaseAuthException(code: 'account-exists-with-different-credential'),
    );

    expect(message, contains('Sign in with'));
    expect(message, contains('link Google from your profile'));
  });

  testWidgets('workspace menu replaces bottom navigation and selects a page', (
    tester,
  ) async {
    var selectedIndex = 0;
    const destinations = [
      FadeMenuDestination('Overview', Icons.dashboard_outlined),
      FadeMenuDestination('Shops', Icons.storefront_outlined),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: FadeTheme.dark,
        home: StatefulBuilder(
          builder: (context, updateState) => Scaffold(
            appBar: AppBar(
              leading: Builder(
                builder: (context) => IconButton(
                  tooltip: 'Open menu',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu),
                ),
              ),
            ),
            drawer: FadeNavigationDrawer(
              roleName: 'ADMIN',
              destinations: destinations,
              selectedIndex: selectedIndex,
              onSelected: (index) => updateState(() => selectedIndex = index),
            ),
            body: Text('Selected page: $selectedIndex'),
          ),
        ),
      ),
    );

    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();

    expect(find.text('Selected page: 1'), findsOneWidget);
  });

  testWidgets('profile image preview is circular', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FadeTheme.dark,
        home: Scaffold(
          body: ImageUploadField(
            imageKind: 'profile',
            circularPreview: true,
            onUploaded: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(ClipOval), findsOneWidget);
    expect(tester.getSize(find.byType(ClipOval)), const Size(150, 150));
  });
}
