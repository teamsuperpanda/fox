import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fox/l10n/app_localizations.dart';
import 'package:fox/models/note.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/deep_links.dart';
import 'package:fox/services/notes_controller.dart';
import 'package:fox/services/widget_snapshot.dart';

import 'test_helpers.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  WidgetSnapshot build(
    List<Note> notes, {
    bool redactTitles = false,
    String? accentColor,
    int maxNotes = 5,
    DateTime? now,
  }) {
    return buildWidgetSnapshot(
      notes: notes,
      l10n: l10n,
      accentColor: accentColor,
      redactTitles: redactTitles,
      maxNotes: maxNotes,
      now: now ?? DateTime(2026, 12, 20),
    );
  }

  group('buildWidgetSnapshot', () {
    test('orders pinned notes first, then most recently updated', () {
      final snapshot = build([
        makeNote(
          id: 'old',
          title: 'Old',
          updatedAt: DateTime(2026),
        ),
        makeNote(
          id: 'pinned',
          title: 'Pinned',
          pinned: true,
          updatedAt: DateTime(2020),
        ),
        makeNote(
          id: 'new',
          title: 'New',
          updatedAt: DateTime(2026, 12),
        ),
      ]);

      expect(
        snapshot.notes.map((note) => note.id).toList(),
        ['pinned', 'new', 'old'],
      );
      expect(snapshot.notes.first.pinned, isTrue);
    });

    test('drops trashed notes and caps the list', () {
      final notes = [
        for (var i = 0; i < 8; i++)
          makeNote(
            id: 'note-$i',
            title: 'Note $i',
            updatedAt: DateTime(2026, 1, i + 1),
          ),
        makeNote(
          id: 'trashed',
          title: 'Trashed',
          deletedAt: DateTime(2026, 2),
          updatedAt: DateTime(2026, 12, 31),
        ),
      ];

      final snapshot = build(notes);

      expect(snapshot.notes, hasLength(5));
      expect(snapshot.notes.map((note) => note.id), isNot(contains('trashed')));
      expect(snapshot.notes.first.id, 'note-7');
    });

    test('drops archived notes even when pinned and recent', () {
      final snapshot = build([
        makeNote(
          id: 'archived-pinned',
          title: 'Archived Pinned',
          pinned: true,
          archivedAt: DateTime(2026, 12, 19),
          updatedAt: DateTime(2026, 12, 20),
        ),
        makeNote(id: 'live', title: 'Live', updatedAt: DateTime(2026, 12, 2)),
      ]);

      expect(snapshot.notes.map((note) => note.id), ['live']);
    });

    test('keeps only a short preview and title', () {
      final longTitle = 'Title ${'x' * 100}';
      final longBody = 'word ' * 60;
      final snapshot = build([
        makeNote(
          id: 'long',
          title: longTitle,
          content: noteContent(longBody).deltaJson,
        ),
      ]);

      final note = snapshot.notes.single;
      expect(note.title, endsWith('...'));
      expect(note.title.length, lessThanOrEqualTo(83));
      expect(note.preview, endsWith('...'));
      expect(note.preview.length, lessThanOrEqualTo(123));
      expect(note.preview.contains(RegExp(r'\s{2,}')), isFalse);
    });

    test('carries the note colour and default accent', () {
      final snapshot = build([
        makeNote(id: 'c', color: '#FF5252'),
      ]);

      expect(snapshot.notes.single.color, '#FF5252');
      expect(snapshot.accent, colorToHex(accentColorOptions.first));
      expect(snapshot.version, widgetSnapshotVersion);
      expect(
          snapshot.generatedAt, DateTime(2026, 12, 20).millisecondsSinceEpoch);
    });

    test('uses localized labels', () {
      final snapshot =
          build([], accentColor: '#123456', now: DateTime(2026, 1, 2));

      expect(snapshot.labels.quickCapture, l10n.widgetQuickCapture);
      expect(snapshot.labels.newNote, l10n.widgetNewNote);
      expect(snapshot.labels.recentNotes, l10n.widgetRecentNotes);
      expect(snapshot.labels.noNotes, l10n.widgetNoNotes);
      expect(snapshot.labels.untitledNote, l10n.widgetUntitledNote);
      expect(snapshot.labels.hiddenTitles, l10n.widgetHiddenTitles);
      expect(snapshot.redacted, isFalse);
    });

    test('redaction hides titles and previews but keeps note ids', () {
      final snapshot = build(
        [
          makeNote(
            id: 'secret',
            title: 'Bank details',
            content: noteContent('1234 5678').deltaJson,
          ),
        ],
        redactTitles: true,
      );

      expect(snapshot.redacted, isTrue);
      final note = snapshot.notes.single;
      expect(note.id, 'secret');
      expect(note.title, isEmpty);
      expect(note.preview, isEmpty);
      expect(snapshot.encode(), isNot(contains('Bank details')));
      expect(snapshot.encode(), isNot(contains('1234')));
    });
  });

  group('WidgetSnapshot encoding', () {
    test('round-trips through encode and decode', () {
      final snapshot = build(
        [
          makeNote(
            id: 'a1',
            title: 'Groceries',
            content: noteContent('Milk and bread').deltaJson,
            pinned: true,
            color: '#66BB6A',
          ),
        ],
        accentColor: '#5B8DBE',
        now: DateTime(2026, 12, 20, 10, 30),
      );

      final decoded = WidgetSnapshot.decode(snapshot.encode());

      expect(decoded, isNotNull);
      expect(decoded!.version, snapshot.version);
      expect(decoded.generatedAt, snapshot.generatedAt);
      expect(decoded.accent, '#5B8DBE');
      expect(decoded.redacted, isFalse);
      expect(decoded.labels.quickCapture, l10n.widgetQuickCapture);
      expect(decoded.labels.hiddenTitles, l10n.widgetHiddenTitles);
      final note = decoded.notes.single;
      expect(note.id, 'a1');
      expect(note.title, 'Groceries');
      expect(note.preview, 'Milk and bread');
      expect(note.pinned, isTrue);
      expect(note.color, '#66BB6A');
    });

    test('rejects corrupt and unsupported payloads', () {
      expect(WidgetSnapshot.decode('not json'), isNull);
      expect(WidgetSnapshot.decode('[]'), isNull);
      expect(WidgetSnapshot.decode('{"version":2,"notes":[]}'), isNull);
      expect(WidgetSnapshot.decode('{"notes":[]}'), isNull);
    });

    test('drops malformed notes and fills missing fields', () {
      final decoded = WidgetSnapshot.decode(
        '{"version":1,"notes":[{"id":"ok"},{"title":"no id"},42]}',
      );

      expect(decoded, isNotNull);
      expect(decoded!.accent, defaultAccentHex);
      expect(decoded.redacted, isFalse);
      expect(decoded.notes, hasLength(1));
      expect(decoded.notes.single.id, 'ok');
      expect(decoded.notes.single.pinned, isFalse);
    });
  });

  group('widget deep links', () {
    test('a snapshot note id opens the note through the deep link parser',
        () async {
      final controller = NotesController(MockRepository());
      await controller.load();
      await controller.mutations.addOrUpdate(
        title: 'Pinned',
        content: noteContent('body'),
      );
      final note = controller.notes.single;
      final snapshot = build([note], now: DateTime(2026, 12, 20));

      final route = parseFoxLink('fox://note/${snapshot.notes.single.id}');

      expect(route, isA<FoxNoteRoute>());
      final action = resolveFoxAction(route!, controller);
      expect(
        action,
        isA<OpenNoteAction>().having((a) => a.note.id, 'note id', note.id),
      );
    });

    test('the quick add link resolves to a new note', () async {
      final controller = NotesController(MockRepository());
      await controller.load();

      final route = parseFoxLink('fox://new');

      expect(route, isA<FoxNewNoteRoute>());
      expect(
        resolveFoxAction(route!, controller),
        isA<OpenNewNoteAction>(),
      );
    });
  });
}
