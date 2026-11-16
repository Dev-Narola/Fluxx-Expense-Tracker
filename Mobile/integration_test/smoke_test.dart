// End-to-end: log in, add an expense, see it in the list (T1).
//
// Needs a phone or emulator and the live server. Use a test account, never your own:
//   flutter test integration_test/smoke_test.dart \
//     --dart-define=FLUX_TEST_EMAIL=test@example.com \
//     --dart-define=FLUX_TEST_PASSWORD=...
// Start from a fresh install (or clear the app's data) so it begins at onboarding.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flux/main.dart' as app;

const _email = String.fromEnvironment('FLUX_TEST_EMAIL');
const _password = String.fromEnvironment('FLUX_TEST_PASSWORD');

/// Pumps until [finder] shows up. The server can take a minute to wake up.
Future<void> waitFor(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 120)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 500));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for $finder');
}

Future<void> tapIfShown(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isNotEmpty) {
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('log in, add an expense, find it in the list', (tester) async {
    expect(_email.isNotEmpty && _password.isNotEmpty, isTrue,
        reason: 'Pass FLUX_TEST_EMAIL and FLUX_TEST_PASSWORD with --dart-define');

    app.main();
    await waitFor(tester, find.textContaining(RegExp('SKIP|Sign In')));
    await tapIfShown(tester, find.text('SKIP'));

    // Login
    await waitFor(tester, find.text('Sign In'));
    await tester.enterText(find.byType(TextField).at(0), _email);
    await tester.enterText(find.byType(TextField).at(1), _password);
    await tester.tap(find.text('Sign In'));

    // Home (answer the one-time SMS question if it appears)
    await waitFor(tester, find.text('Expense'));
    await tapIfShown(tester, find.text('Not now'));

    // Add an expense with a unique title
    final title = 'Smoke ${DateTime.now().millisecondsSinceEpoch}';
    await tester.tap(find.text('Expense'));
    await waitFor(tester, find.text('SAVE EXPENSE'));
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '42');
    await tester.enterText(find.byType(TextField).at(1), title);
    // First category in the grid
    await tester.tap(find.byType(InkWell).at(0), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SAVE EXPENSE'));
    await tester.tap(find.text('SAVE EXPENSE'));

    // Back on Home; open the full list and look for it
    await waitFor(tester, find.text('Expense'));
    await tester.tap(find.text('VIEW ALL').first, warnIfMissed: false);
    await waitFor(tester, find.text(title));
    expect(find.text(title), findsWidgets);
  });
}
