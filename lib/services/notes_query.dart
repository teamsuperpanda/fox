import 'package:fox/models/note.dart';
import 'package:fox/services/constants.dart';
import 'package:fox/services/note_search.dart';

enum SortBy {
  titleAsc,
  titleDesc,
  dateAsc,
  dateDesc,
}

/// Pure filter and sort logic for the note list.
///
/// Has no repository, no notifier and no state, so it can be tested with plain
/// lists. `NotesController` owns the mutable inputs and calls [apply].
class NotesQuery {
  const NotesQuery();

  /// Returns the notes visible for [folderId], [tag] and [searchTerm] in
  /// [sortBy] order. Pinned notes always sort first, and a search ranks the
  /// remaining notes by relevance. The input list is not mutated.
  List<Note> apply(
    List<Note> notes, {
    required SortBy sortBy,
    String? folderId,
    String? tag,
    String searchTerm = '',
  }) {
    final copy = [...notes];

    if (folderId != null) {
      if (folderId == AppConstants.unfiledFolderId) {
        copy.retainWhere((note) => note.folderId == null);
      } else {
        copy.retainWhere((note) => note.folderId == folderId);
      }
    }

    if (tag != null) {
      copy.retainWhere((note) => note.tags.contains(tag));
    }

    final query = SearchQuery(searchTerm);
    final relevance = <String, int>{};
    if (!query.isEmpty) {
      copy.retainWhere((note) {
        final score = scoreNote(note, query);
        if (score == null) return false;
        relevance[note.id] = score;
        return true;
      });
    }

    // Folding a title decodes and normalises it, which is too much work to
    // repeat twice per comparison: fold each once, before the sort.
    final foldedTitles = sortBy == SortBy.titleAsc || sortBy == SortBy.titleDesc
        ? {for (final note in copy) note.id: foldText(note.title)}
        : const <String, String>{};

    copy.sort((a, b) => _compare(a, b, sortBy, relevance, foldedTitles));
    return copy;
  }

  int _compare(
    Note a,
    Note b,
    SortBy sortBy,
    Map<String, int> relevance,
    Map<String, String> foldedTitles,
  ) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;

    final byScore = (relevance[b.id] ?? 0).compareTo(relevance[a.id] ?? 0);
    if (byScore != 0) return byScore;

    switch (sortBy) {
      case SortBy.titleAsc:
        return _compareTitles(a, b, foldedTitles);
      case SortBy.titleDesc:
        return _compareTitles(b, a, foldedTitles);
      case SortBy.dateAsc:
        return a.updatedAt.compareTo(b.updatedAt);
      case SortBy.dateDesc:
        return b.updatedAt.compareTo(a.updatedAt);
    }
  }

  /// Case and diacritic insensitive title ordering. Equal titles fall back to
  /// newest first, then to id, so the order is deterministic.
  static int _compareTitles(
    Note a,
    Note b,
    Map<String, String> foldedTitles,
  ) {
    final byTitle = foldedTitles[a.id]!.compareTo(foldedTitles[b.id]!);
    if (byTitle != 0) return byTitle;
    final byDate = b.updatedAt.compareTo(a.updatedAt);
    if (byDate != 0) return byDate;
    return a.id.compareTo(b.id);
  }
}
