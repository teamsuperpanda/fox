import 'package:fox/models/note.dart';
import 'package:fox/services/notes_controller.dart';

/// A link target a `fox://` link asks for.
sealed class FoxRoute {
  const FoxRoute();
}

/// `fox://new`: start a new note.
final class FoxNewNoteRoute extends FoxRoute {
  const FoxNewNoteRoute();
}

/// `fox://search`: open the note list with the search field.
final class FoxSearchRoute extends FoxRoute {
  const FoxSearchRoute();
}

/// `fox://note/<id>`: open the note with [id].
final class FoxNoteRoute extends FoxRoute {
  const FoxNoteRoute(this.id);

  final String id;
}

/// What the app should do for a link, resolved against the loaded notes.
sealed class FoxLinkAction {
  const FoxLinkAction();
}

final class OpenNewNoteAction extends FoxLinkAction {
  const OpenNewNoteAction();
}

final class OpenSearchAction extends FoxLinkAction {
  const OpenSearchAction();
}

final class OpenNoteAction extends FoxLinkAction {
  const OpenNoteAction(this.note);

  final Note note;
}

/// The link named a note that is not in the library: deleted, trashed, or
/// written by another device.
final class NoteNotFoundAction extends FoxLinkAction {
  const NoteNotFoundAction(this.id);

  final String id;
}

/// Parses a `fox://` link, or null when it is not one this app understands.
///
/// Both `fox://new` and `fox:new` are accepted, because a link handler on the
/// other side may normalise the two slashes either way.
FoxRoute? parseFoxLink(String? link) {
  final uri = link == null ? null : Uri.tryParse(link);
  if (uri == null || uri.scheme.toLowerCase() != 'fox') return null;
  // The target is the host for `fox://new` and a path segment for `fox:new`.
  final segments = [
    if (uri.host.isNotEmpty) uri.host,
    ...uri.pathSegments.where((segment) => segment.isNotEmpty),
  ];
  if (segments.length == 1) {
    return switch (segments.single) {
      'new' => const FoxNewNoteRoute(),
      'search' => const FoxSearchRoute(),
      _ => null,
    };
  }
  if (segments.length == 2 &&
      segments.first == 'note' &&
      _isNoteId(segments.last)) {
    return FoxNoteRoute(segments.last);
  }
  return null;
}

/// Maps a parsed route to the note it names, or to the not-found action when
/// no live note carries that id.
FoxLinkAction resolveFoxAction(FoxRoute route, NotesController controller) {
  switch (route) {
    case FoxNewNoteRoute():
      return const OpenNewNoteAction();
    case FoxSearchRoute():
      return const OpenSearchAction();
    case FoxNoteRoute(:final id):
      final note = controller.find(id);
      return note == null ? NoteNotFoundAction(id) : OpenNoteAction(note);
  }
}

/// Note ids are UUIDs, so a decoded segment with whitespace cannot be one.
bool _isNoteId(String id) => !id.contains(RegExp(r'\s'));
