/// Tags added in the tag manager that no note carries yet. They stay
/// available for autocomplete and show a zero note count until a note uses
/// them or they are deleted.
class StandaloneTags {
  final Set<String> _tags = {};

  Set<String> get values => Set.unmodifiable(_tags);

  Set<String> snapshot() => Set.of(_tags);

  bool contains(String tag) => _tags.contains(tag);

  void add(String tag) => _tags.add(tag);

  bool remove(String tag) => _tags.remove(tag);

  Set<String> withRename(String from, String to) {
    final updated = Set<String>.of(_tags);
    if (updated.remove(from)) updated.add(to);
    return updated;
  }

  void replace(Set<String> tags) {
    _tags
      ..clear()
      ..addAll(tags);
  }
}
