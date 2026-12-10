import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/widgets/export_passphrase_dialog.dart';

import 'test_helpers.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    required bool confirm,
  }) async {
    await tester.pumpWidget(
      buildTestApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showExportPassphraseDialog(context, confirm: confirm),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('returns the passphrase once confirmed', (tester) async {
    String? result;
    await tester.pumpWidget(
      buildTestApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result =
                    await showExportPassphraseDialog(context, confirm: true);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no recovery'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'long enough');
    await tester.enterText(find.byType(TextFormField).at(1), 'long enough');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(result, 'long enough');
  });

  testWidgets('rejects a short passphrase', (tester) async {
    await show(tester, confirm: true);

    await tester.enterText(find.byType(TextFormField).at(0), 'short');
    await tester.enterText(find.byType(TextFormField).at(1), 'short');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.byType(ExportPassphraseDialog), findsOneWidget);
  });

  testWidgets('rejects a mismatched confirmation', (tester) async {
    await show(tester, confirm: true);

    await tester.enterText(find.byType(TextFormField).at(0), 'long enough');
    await tester.enterText(find.byType(TextFormField).at(1), 'long enough 2');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('The passphrases do not match'), findsOneWidget);
  });

  testWidgets('returns null when cancelled', (tester) async {
    await show(tester, confirm: false);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(ExportPassphraseDialog), findsNothing);
  });
}
