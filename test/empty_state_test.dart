import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/widgets/empty_state.dart';

import 'test_helpers.dart';

void main() {
  group('EmptyState Widget', () {
    testWidgets('displays "No notes yet..." message by default',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notes yet...'), findsOneWidget);
    });

    testWidgets('displays search message when isSearching is true',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(isSearching: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notes match your search.'), findsOneWidget);
      expect(find.text('No notes yet...'), findsNothing);
    });

    testWidgets('displays filter message when only filters are active',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(hasActiveFilters: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notes match the filters.'), findsOneWidget);
      expect(find.text('No notes yet...'), findsNothing);
      expect(find.byIcon(Icons.notes_outlined), findsNothing);
    });

    testWidgets('an all-archived library offers the archive', (tester) async {
      var opened = false;
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: EmptyState(
              allArchived: true,
              onViewArchive: () => opened = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All notes are archived'), findsOneWidget);
      expect(find.text('No notes yet...'), findsNothing);
      expect(find.byIcon(Icons.archive_outlined), findsOneWidget);

      await tester.tap(find.text('View archive'));
      expect(opened, isTrue);
    });

    testWidgets('renders its primary action and runs it', (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(
            body: EmptyState(
              isSearching: true,
              actionLabel: 'Clear search',
              onAction: () => tapped++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No notes match your search.'), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      expect(tapped, 1);
    });

    testWidgets('displays folder message when the folder is empty',
        (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(isEmptyFolder: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This folder has no notes yet.'), findsOneWidget);
      expect(find.text('No notes yet...'), findsNothing);
    });

    testWidgets('content is wrapped in a Center widget', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.notes_outlined), findsOneWidget);
      expect(find.text('No notes yet...'), findsOneWidget);
    });

    testWidgets('uses theme text style', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Scaffold(
            body: EmptyState(),
          ),
          theme: ThemeData(
            textTheme: const TextTheme(
              titleMedium: TextStyle(fontSize: 20),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textWidget = tester.widget<Text>(find.text('No notes yet...'));
      expect(textWidget.style?.fontSize, equals(20));
    });
  });
}
