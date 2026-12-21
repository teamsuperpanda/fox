import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/about_page.dart';
import 'package:fox/archive_page.dart';
import 'package:fox/home_page.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/search_filters.dart';
import 'package:fox/note_detail_page.dart';
import 'package:fox/providers/theme_provider.dart';
import 'package:fox/services/app_info.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/settings_service.dart';
import 'package:fox/widgets/search_filters_bar.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import 'test_helpers.dart';

Widget _buildHome({required NotesController controller}) {
  return HomePage(controller: controller);
}

Widget _themedHome(NotesController controller, ThemeProvider themeProvider) {
  return ChangeNotifierProvider.value(
    value: themeProvider,
    child: Consumer<ThemeProvider>(
      builder: (context, theme, _) => MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          FlutterQuillLocalizations.delegate,
        ],
        supportedLocales: [
          ...AppLocalizations.supportedLocales,
          ...FlutterQuillLocalizations.supportedLocales,
        ],
        theme: ThemeData.light(),
        darkTheme: ThemeData.dark(),
        themeMode: theme.themeMode,
        home: HomePage(controller: controller),
      ),
    ),
  );
}

/// The app bar overflow button, distinct from the per-row note menu.
final Finder _appBarMenu = find.descendant(
  of: find.byType(AppBar),
  matching: find.byIcon(Icons.more_vert),
);

/// Rotation applied to the FAB, in radians, read from its [Transform].
double _fabAngle(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find
        .ancestor(
          of: find.byType(FloatingActionButton),
          matching: find.byType(Transform),
        )
        .first,
  );
  final matrix = transform.transform;
  return math.atan2(matrix.entry(1, 0), matrix.entry(0, 0));
}

void main() {
  group('HomePage', () {
    late MockRepository mockRepo;
    late NotesController controller;

    setUp(() {
      mockRepo = MockRepository();
      controller = NotesController(mockRepo);
    });

    testWidgets('shows empty state when no notes exist', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      expect(find.text('No notes yet...'), findsOneWidget);
    });

    testWidgets('empty dashboard has no duplicate add-note button',
        (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.text('No notes yet...'), findsOneWidget);
      expect(find.text('Add note'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
      // The FAB is the single add affordance, with its tooltip intact.
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.byTooltip('Add note'), findsOneWidget);
    });

    testWidgets('shows note in list when note exists', (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test Note', content: noteContent());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      expect(find.text('Test Note'), findsOneWidget);
    });

    testWidgets('FAB opens note detail page', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(NoteDetailPage), findsOneWidget);
    });

    testWidgets('the Unfiled view does not say the folder is empty',
        (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.setSelectedFolder(AppConstants.unfiledFolderId);
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.text('This folder has no notes yet.'), findsNothing);
      expect(find.text('No notes yet...'), findsOneWidget);
    });

    testWidgets('the swipe hint appears when onboarding completes',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      expect(
        find.text(
            'Swipe a note to pin it, or swipe the other way to delete it.'),
        findsNothing,
      );

      await controller.completeOnboarding();
      await tester.pump();

      expect(
        find.text(
            'Swipe a note to pin it, or swipe the other way to delete it.'),
        findsOneWidget,
      );
      expect(controller.swipeHintShown, isTrue);
    });

    testWidgets('the swipe hint waits for the top route to close',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();
      final context = tester.element(find.byType(HomePage));

      // Models a pushed editor (or the welcome) sitting above the list.
      unawaited(
        showDialog<void>(
          context: context,
          builder: (_) => const AlertDialog(title: Text('Editor')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await controller.completeOnboarding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text(
            'Swipe a note to pin it, or swipe the other way to delete it.'),
        findsNothing,
      );
      expect(controller.swipeHintShown, isFalse);

      Navigator.of(context).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.swipeHintShown, isTrue);
    });

    testWidgets('Search icon toggles search bar when notes exist',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();

      expect(find.byType(TextField), findsWidgets);
    });

    testWidgets('Folder icon opens folders dialog', (tester) async {
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.folder_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Folders'), findsOneWidget);
    });

    testWidgets('narrow bar pins search and theme and overflow holds the rest',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(tester.takeException(), isNull);
      final search = find.byTooltip('Search...');
      final theme = find.byTooltip('Toggle theme');
      expect(search, findsOneWidget);
      expect(theme, findsOneWidget);
      expect(_appBarMenu, findsOneWidget);
      for (final control in [search, theme, _appBarMenu]) {
        final rect = tester.getRect(control);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(360));
      }

      await tester.tap(_appBarMenu);
      await tester.pumpAndSettle();
      expect(find.text('Manage Tags'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Trash'), findsOneWidget);
      expect(find.text('Archived notes'), findsOneWidget);
      expect(find.text('View options'), findsOneWidget);
      expect(find.text('Repair notes'), findsNothing);
      expect(find.text('Search...'), findsNothing);
      expect(find.text('Toggle theme'), findsNothing);
      expect(find.text('Clear search'), findsNothing);

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('View options'), findsNothing);
    });

    testWidgets('pinned search toggles search and clear', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byTooltip('Search...'));
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byTooltip('Clear search'), findsOneWidget);
      expect(find.byTooltip('Search...'), findsNothing);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Search...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('pinned search is disabled when there are no notes',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byTooltip('Search...'),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('pinned theme button toggles the theme', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      final provider = Provider.of<ThemeProvider>(
        tester.element(find.byType(HomePage)),
        listen: false,
      );
      final before = provider.themeMode;
      final beforeIcon = provider.getThemeIcon();
      expect(find.byTooltip('Toggle theme'), findsOneWidget);
      expect(find.byIcon(beforeIcon), findsOneWidget);

      await tester.tap(find.byTooltip('Toggle theme'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(provider.themeMode, isNot(before));
      expect(find.byIcon(provider.getThemeIcon()), findsOneWidget);
    });

    testWidgets('wide app bar keeps every action as a direct icon',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.byTooltip('Search...'), findsOneWidget);
      expect(find.byTooltip('Manage Tags'), findsOneWidget);
      expect(find.byTooltip('Folders'), findsOneWidget);
      expect(find.byTooltip('Trash'), findsOneWidget);
      expect(find.byTooltip('Archived notes'), findsOneWidget);
      expect(find.byTooltip('View options'), findsOneWidget);
      expect(find.byTooltip('Toggle theme'), findsOneWidget);
      expect(find.byTooltip('More actions'), findsNothing);
    });

    testWidgets('narrow app bar labels and layout work right to left',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(
        buildTestApp(
          _buildHome(controller: controller),
          locale: const Locale('ar'),
        ),
      );
      await tester.pump();

      final context = tester.element(find.byType(HomePage));
      final l10n = AppLocalizations.of(context);
      expect(Directionality.of(context), TextDirection.rtl);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip(l10n.search), findsOneWidget);
      expect(find.byTooltip(l10n.toggleTheme), findsOneWidget);
      expect(find.byTooltip(l10n.moreActions), findsOneWidget);

      await tester.tap(find.byTooltip(l10n.search));
      await tester.pump();
      expect(find.byTooltip(l10n.clearSearch), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('overflow menu holds the view options', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.setFabAnimation(false);
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.byIcon(Icons.tune), findsNothing);
      await tester.tap(_appBarMenu);
      await tester.pumpAndSettle();

      expect(find.text('View options'), findsOneWidget);
    });

    testWidgets('overflow menu has a GitHub link below What is new',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      String? launched;
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'launch') return null;
        launched = (call.arguments as Map)['url'] as String;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await controller.setFabAnimation(false);
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(_appBarMenu);
      await tester.pumpAndSettle();

      final whatsNew = tester.getRect(find.text("What's new"));
      final github = tester.getRect(find.text('GitHub'));
      expect(github.top, greaterThan(whatsNew.top));

      await tester.tap(find.text('GitHub'));
      await tester.pumpAndSettle();

      expect(launched, AppInfo.repositoryUrl);
    });

    testWidgets('app bar actions fit a 360 dp phone without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(_appBarMenu, findsOneWidget);
      expect(find.byTooltip('Search...'), findsOneWidget);
      expect(find.byTooltip('Toggle theme'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Search...'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final field = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(TextField),
      );
      expect(field, findsOneWidget);
      expect(tester.getSize(field).width, greaterThan(0));
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.folder_outlined),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the app bar keeps the search field at 420 dp', (tester) async {
      tester.view.physicalSize = const Size(420, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(_appBarMenu, findsOneWidget);
      await tester.tap(find.byTooltip('Search...'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final field = find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(TextField),
      );
      expect(field, findsOneWidget);
      expect(tester.getSize(field).width, greaterThan(0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the action row tracks notes added after the first build',
        (tester) async {
      await controller.load();
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      IconButton search() => tester.widget<IconButton>(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.widgetWithIcon(IconButton, Icons.search),
            ),
          );
      expect(search().onPressed, isNull);

      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      await tester.pump();

      expect(search().onPressed, isNotNull);
    });

    testWidgets('an all-archived library points at the archive',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Shelved', content: noteContent());
      await controller.mutations.archiveWrites.archive(
        controller.notes.single.id,
      );

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.text('No notes yet...'), findsNothing);
      expect(find.text('All notes are archived'), findsOneWidget);

      await tester.tap(find.text('View archive'));
      await tester.pumpAndSettle();

      expect(find.byType(ArchivePage), findsOneWidget);
    });
    testWidgets('creating a note clears an active search', (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Tax return', content: noteContent());
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      // Open the search bar and search for something the new note won't match.
      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'tax');
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.searchTerm, 'tax');
      expect(controller.notes.map((n) => n.title), ['Tax return']);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.enterText(
        find
            .descendant(
              of: find.byType(NoteDetailPage),
              matching: find.byType(TextField),
            )
            .first,
        'Groceries',
      );
      await tapNoteSave(tester);
      await tester.pumpAndSettle();

      expect(controller.searchTerm, isEmpty);
      expect(find.byType(TextField), findsNothing); // search bar closed
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Tax return'), findsOneWidget);
    });

    testWidgets('collapses eight app bar actions into one menu at 320 dp',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await controller.load();
      await mockRepo.upsert(
        makeNote(id: 'broken', title: 'Garbled', content: '{"broken":'),
      );
      await controller.load();

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(_appBarMenu, findsOneWidget);
      expect(find.byIcon(Icons.tune), findsNothing);

      await tester.tap(_appBarMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Repair notes'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Archived notes'), findsOneWidget);
      expect(find.text('View options'), findsOneWidget);
      expect(find.text('Toggle theme'), findsNothing);
      expect(find.byTooltip('Search...'), findsOneWidget);
      expect(find.byTooltip('Toggle theme'), findsOneWidget);
    });

    testWidgets('overflow menu tracks notes added after the first build',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await controller.load();
      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(_appBarMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Repair notes'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 300));

      await mockRepo.upsert(
        makeNote(id: 'broken', title: 'Garbled', content: '{"broken":'),
      );
      await controller.load();
      await tester.pump();

      await tester.tap(_appBarMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Repair notes'), findsOneWidget);
    });

    testWidgets('collapses the app bar actions at 320 dp and 200% text scale',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await controller.load();
      await mockRepo.upsert(
        makeNote(id: 'broken', title: 'Garbled', content: '{"broken":'),
      );
      await controller.load();

      await tester.pumpWidget(
        buildTestApp(
          _buildHome(controller: controller),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(_appBarMenu, findsOneWidget);

      await tester.tap(_appBarMenu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('Repair notes'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Archived notes'), findsOneWidget);
      expect(find.text('View options'), findsOneWidget);
      expect(find.text('Toggle theme'), findsNothing);
      expect(find.byTooltip('Search...'), findsOneWidget);
      expect(find.byTooltip('Toggle theme'), findsOneWidget);
    });

    testWidgets('repair action lists unparseable notes', (tester) async {
      await controller.load();
      await mockRepo.upsert(
        makeNote(id: 'broken', title: 'Garbled', content: '{"broken":'),
      );
      await controller.load();

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.byIcon(Icons.report_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.report_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Repair notes'), findsOneWidget);
      expect(find.text('Garbled'), findsWidgets);
    });

    testWidgets('note created under a folder filter is filed in that folder',
        (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      final folderId = controller.folders.first.id;
      await controller.setSelectedFolder(folderId);
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        tester
            .widget<NoteDetailPage>(find.byType(NoteDetailPage))
            .initialFolderId,
        folderId,
      );

      await tester.enterText(find.byType(TextField).first, 'Filed note');
      await tapNoteSave(tester);
      await tester.pumpAndSettle();

      expect(controller.notes.single.title, 'Filed note');
      expect(controller.notes.single.folderId, folderId);
      expect(find.text('Filed note'), findsOneWidget);
    });

    testWidgets('note created under the Unfiled filter has no folder',
        (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.setSelectedFolder(AppConstants.unfiledFolderId);
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        tester
            .widget<NoteDetailPage>(find.byType(NoteDetailPage))
            .initialFolderId,
        isNull,
      );

      await tester.enterText(find.byType(TextField).first, 'Loose note');
      await tapNoteSave(tester);
      await tester.pumpAndSettle();

      expect(controller.notes.single.folderId, isNull);
      expect(find.text('Loose note'), findsOneWidget);
    });

    testWidgets('FAB starts upright when its animation is disabled',
        (tester) async {
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(_fabAngle(tester), closeTo(0, 1e-6));

      // It must stay upright while idle as well.
      await tester.pump(const Duration(seconds: 2));
      expect(_fabAngle(tester), closeTo(0, 1e-6));
    });

    testWidgets('FAB animates from upright when its animation is enabled',
        (tester) async {
      expect(controller.fabAnimation, isTrue);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      expect(_fabAngle(tester), closeTo(0, 1e-6));

      // The repeating ticker records its zero point on the following frame.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_fabAngle(tester).abs(), greaterThan(0.01));
    });

    testWidgets('clearing the folder filter updates the title', (tester) async {
      await controller.load();
      await controller.mutations.folderWrites.addFolder('Work');
      await controller.setSelectedFolder(controller.folders.first.id);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Work')),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ActionChip, 'All Notes'));
      await tester.pump();

      expect(controller.selectedFolderId, isNull);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Work')),
        findsNothing,
      );
      expect(
        find.descendant(
            of: find.byType(AppBar), matching: find.text('Fox List')),
        findsOneWidget,
      );
    });

    testWidgets('search shows the filters bar with a result count',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();

      expect(find.byType(SearchFiltersBar), findsOneWidget);
      expect(find.text('1 result'), findsOneWidget);
    });

    testWidgets('filter chip bar stays visible after clearing the query',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Test', content: noteContent());
      controller.setFilters(const SearchFilters(pinnedOnly: true));

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.byType(SearchFiltersBar), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
    });

    testWidgets('a filter that matches nothing shows the filtered empty state',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Unpinned', content: noteContent());
      controller.setFilters(const SearchFilters(pinnedOnly: true));

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(find.text('No notes match the filters.'), findsOneWidget);
      expect(find.text('No notes yet...'), findsNothing);
      expect(find.text('No results'), findsOneWidget);
    });

    testWidgets('clearing the search also clears an active filter',
        (tester) async {
      await controller.load();
      await controller.mutations
          .addOrUpdate(title: 'Unpinned', content: noteContent());
      controller.setFilters(const SearchFilters(pinnedOnly: true));

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, 'nothing matches');
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('No notes match your search.'), findsOneWidget);

      // The label says clear search, so it must clear the filter too or the
      // list stays empty for the same filter.
      await tester.tap(find.text('Clear search'));
      await tester.pump();

      expect(controller.searchTerm, isEmpty);
      expect(controller.filters.isActive, isFalse);
      expect(find.text('Unpinned'), findsOneWidget);
    });

    testWidgets('a failed filter write keeps the folder name and the filter',
        (tester) async {
      final settings = ArmableSettingsService();
      final failController = NotesController(
        MockRepository(),
        settingsRepository: settings,
      );
      await failController.load();
      await failController.mutations.folderWrites.addFolder('Work');
      await failController.setSelectedFolder(failController.folders.single.id);
      settings.failFolderWrites = true;

      await tester.pumpWidget(
        buildTestApp(_buildHome(controller: failController)),
      );
      await tester.pump();

      await tester.tap(find.widgetWithText(ActionChip, 'All Notes'));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(failController.selectedFolderId, failController.folders.single.id);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Work')),
        findsOneWidget,
      );
    });

    testWidgets('the folder name is hidden on a bar too narrow for it',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations.folderWrites.addFolder(
        'A very long folder name that could overflow',
      );
      await controller.setSelectedFolder(controller.folders.single.id);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('A very long folder name that could overflow'),
        ),
        findsNothing,
      );
    });

    testWidgets('a long folder name in the chip bar does not overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await controller.load();
      await controller.mutations.folderWrites.addFolder(
        'A very long folder name that could overflow',
      );
      await controller.setSelectedFolder(controller.folders.single.id);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(ActionChip, 'All Notes'), findsOneWidget);
    });

    testWidgets('About in settings opens the About page', (tester) async {
      PackageInfo.setMockInitialValues(
        appName: 'Fox List',
        packageName: 'fox',
        version: '1.0.0',
        buildNumber: '1',
        buildSignature: '',
      );
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await controller.setFabAnimation(false);

      await tester.pumpWidget(buildTestApp(_buildHome(controller: controller)));
      await tester.pump();

      await tester.tap(_appBarMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('View options'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('About'), 300);
      await tester.ensureVisible(find.text('About'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();

      expect(find.byType(AboutPage), findsOneWidget);
    });

    testWidgets('tapping the theme action flips brightness, icon and text',
        (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await controller.setFabAnimation(false);
      final themeProvider = ThemeProvider(
        settingsRepository: SettingsService(boxes: const ClosedBoxSource()),
      );
      addTearDown(themeProvider.dispose);

      await tester.pumpWidget(_themedHome(controller, themeProvider));
      await tester.pump();

      expect(
        Theme.of(tester.element(find.byType(HomePage))).brightness,
        Brightness.light,
      );
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
      expect(find.byTooltip('Toggle theme'), findsOneWidget);

      await tester.tap(find.byTooltip('Toggle theme'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(themeProvider.themeMode, ThemeMode.dark);
      expect(
        Theme.of(tester.element(find.byType(HomePage))).brightness,
        Brightness.dark,
      );
      expect(find.byIcon(Icons.nightlight_round), findsOneWidget);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsNothing);

      await tester.tap(find.byTooltip('Toggle theme'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        Theme.of(tester.element(find.byType(HomePage))).brightness,
        Brightness.light,
      );
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
    });
  });
}
