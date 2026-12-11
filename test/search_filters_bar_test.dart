import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/models/settings.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/widgets/search_filters_bar.dart';
import 'package:intl/intl.dart';

import 'test_helpers.dart';

/// Persists normally until [failWrites] is set, so only the archived toggle
/// write fails.
class _FailingSettingsService extends SettingsService {
  bool failWrites = false;

  @override
  Future<void> save(Settings settings) {
    if (failWrites) return Future.error(StateError('write failed'));
    return super.save(settings);
  }
}

void main() {
  group('SearchFiltersBar', () {
    late MockRepository repo;
    late NotesController controller;

    setUp(() async {
      repo = MockRepository();
      controller = NotesController(repo);
      await controller.load();
    });

    Future<void> pumpBar(WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: SearchFiltersBar(controller: controller)),
        ),
      );
      await tester.pump();
    }

    testWidgets('shows the result count and filter chips', (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Two', content: noteContent());

      await pumpBar(tester);

      expect(find.text('2 results'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Pinned'), findsOneWidget);
      expect(find.widgetWithText(Chip, 'Tag'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Colour'), findsOneWidget);
      expect(find.text('Date range'), findsOneWidget);
    });

    testWidgets('result count follows the query', (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Two', content: noteContent());

      await pumpBar(tester);
      expect(find.text('2 results'), findsOneWidget);

      controller.setSearchTerm('one');
      await tester.pump();
      expect(find.text('1 result'), findsOneWidget);

      controller.setSearchTerm('nothing matches');
      await tester.pump();
      expect(find.text('No results'), findsOneWidget);
    });

    testWidgets('tapping the pinned chip filters the list', (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'Pinned', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Loose', content: noteContent());
      final pinned = controller.notes.firstWhere((n) => n.title == 'Pinned');
      await controller.mutations.setPinned(pinned.id, true);

      await pumpBar(tester);
      await tester.tap(find.widgetWithText(FilterChip, 'Pinned'));
      await tester.pump();

      expect(controller.filters.pinnedOnly, isTrue);
      expect(find.text('1 result'), findsOneWidget);
    });

    testWidgets('active filters are removable one by one', (tester) async {
      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work'],
      );

      controller.setFilters(
        const SearchFilters(tag: 'work', pinnedOnly: true),
      );
      await pumpBar(tester);

      expect(find.widgetWithText(InputChip, 'work'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);

      final tagChip =
          tester.widget<InputChip>(find.widgetWithText(InputChip, 'work'));
      tagChip.onDeleted!();
      await tester.pump();

      expect(controller.filters.tag, isNull);
      expect(controller.filters.pinnedOnly, isTrue);
    });

    testWidgets('clear filters chip removes every filter', (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      controller.setFilters(const SearchFilters(pinnedOnly: true));
      await pumpBar(tester);

      await tester.tap(find.text('Clear filters'));
      await tester.pump();

      expect(controller.filters.isActive, isFalse);
    });

    testWidgets('scope chip turns folder scoped search on and off',
        (tester) async {
      expect(controller.folders, isEmpty);
      await controller.mutations.folderWrites.addFolder('Work');
      expect(controller.folders, hasLength(1));
      await controller.setSelectedFolder(controller.folders.single.id);
      controller.setSearchTerm('note');
      await pumpBar(tester);

      expect(find.text('All notes'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'All notes'));
      await tester.pump();
      expect(controller.searchScope, SearchScope.folder);
      expect(find.text('This folder'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'This folder'));
      await tester.pump();
      expect(controller.searchScope, SearchScope.all);
    });

    testWidgets('scope chip is hidden without a folder filter', (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      controller.setSearchTerm('one');
      await pumpBar(tester);

      expect(find.text('All notes'), findsNothing);
    });

    testWidgets('scope chip is hidden while the query is empty',
        (tester) async {
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.setSelectedFolder(controller.folders.single.id);
      await pumpBar(tester);

      expect(find.text('All notes'), findsNothing);
      expect(find.text('This folder'), findsNothing);
    });

    testWidgets('every colour swatch has its own label', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBar(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'Colour'));
      await tester.pumpAndSettle();

      for (final label in const [
        'No colour',
        'Red',
        'Deep orange',
        'Amber',
        'Green',
        'Blue',
        'Purple',
        'Brown',
        'Blue grey',
      ]) {
        expect(
          find.bySemanticsLabel(label),
          findsOneWidget,
          reason: 'swatch "$label" is not labelled',
        );
      }
      semantics.dispose();
    });

    testWidgets('picking a colour applies the filter', (tester) async {
      final semantics = tester.ensureSemantics();
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      await pumpBar(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'Colour'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Red'));
      await tester.pumpAndSettle();

      expect(controller.filters.color, '#FF5252');
      expect(find.widgetWithText(InputChip, 'Colour'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the no colour swatch filters to notes without a colour',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await controller.mutations
          .addOrUpdate(title: 'Plain', content: noteContent());
      await controller.mutations.addOrUpdate(
        title: 'Red',
        content: noteContent(),
        color: '#FF5252',
      );
      await pumpBar(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'Colour'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('No colour'));
      await tester.pumpAndSettle();

      expect(controller.filters.color, isEmpty);
      expect(controller.notes.map((n) => n.title), ['Plain']);
      expect(find.widgetWithText(InputChip, 'No colour'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the date chip opens the date range picker', (tester) async {
      await pumpBar(tester);
      await tester.tap(find.widgetWithText(ActionChip, 'Date range'));
      await tester.pumpAndSettle();

      expect(find.byType(DateRangePickerDialog), findsOneWidget);

      Navigator.of(tester.element(find.byType(DateRangePickerDialog))).pop();
      await tester.pumpAndSettle();
      expect(controller.filters.from, isNull);
    });

    testWidgets('the date chip formats the range for the app locale',
        (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'One', content: noteContent());
      final from = DateTime(2024, 1, 5);
      final to = DateTime(2024, 2, 9, 23, 59, 59, 999);
      controller.setFilters(SearchFilters(from: from, to: to));
      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: SearchFiltersBar(controller: controller)),
          locale: const Locale('fr'),
        ),
      );
      await tester.pumpAndSettle();

      final format = DateFormat.yMMMd('fr');
      expect(
        find.text('${format.format(from)} to ${format.format(to)}'),
        findsOneWidget,
      );
    });

    testWidgets('the archived chip toggles archived notes into the search',
        (tester) async {
      await controller.mutations
          .addOrUpdate(title: 'Live', content: noteContent());
      await controller.mutations
          .addOrUpdate(title: 'Shelved', content: noteContent());
      await controller.mutations.archiveWrites.archive(
        controller.notes.firstWhere((note) => note.title == 'Shelved').id,
      );

      await pumpBar(tester);
      expect(find.text('1 result'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'Archived notes'));
      await tester.pump();

      expect(controller.includeArchived, isTrue);
      expect(find.text('2 results'), findsOneWidget);
    });

    testWidgets('a failed archived toggle reports instead of springing back',
        (tester) async {
      final settings = _FailingSettingsService();
      final failing = NotesController(repo, settingsRepository: settings);
      await failing.load();
      settings.failWrites = true;

      await tester.pumpWidget(
        buildTestApp(
          Scaffold(body: SearchFiltersBar(controller: failing)),
        ),
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(FilterChip, 'Archived notes'));
      await tester.pump();

      expect(failing.includeArchived, isFalse);
      expect(
        find.text('Could not save settings: Bad state: write failed'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('active filters and Clear filters fit on a 360dp phone',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.mutations.addOrUpdate(
        title: 'Tagged',
        content: noteContent(),
        tags: ['work'],
        color: '#FF5252',
      );
      controller.setFilters(
        SearchFilters(
          tag: 'work',
          pinnedOnly: true,
          color: '#FF5252',
          from: DateTime(2024, 1, 5),
          to: DateTime(2024, 2, 9, 23, 59, 59, 999),
        ),
      );
      await pumpBar(tester);

      expect(find.text('Clear filters').hitTestable(), findsOneWidget);
      expect(find.text('Pinned').hitTestable(), findsOneWidget);
      expect(
          find.widgetWithText(InputChip, 'work').hitTestable(), findsOneWidget);
      expect(find.widgetWithText(InputChip, 'Colour').hitTestable(),
          findsOneWidget);
      final format = DateFormat.yMMMd('en');
      expect(
        find
            .text('${format.format(DateTime(2024, 1, 5))} to '
                '${format.format(DateTime(2024, 2, 9, 23, 59, 59, 999))}')
            .hitTestable(),
        findsOneWidget,
      );
    });
  });
}
