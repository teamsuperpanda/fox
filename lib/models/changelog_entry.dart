/// A user-facing changelog entry for one app version.
class ChangelogEntry {
  const ChangelogEntry({
    required this.version,
    required this.groups,
  });

  final String version;
  final List<ChangelogGroup> groups;
}

class ChangelogGroup {
  const ChangelogGroup({
    required this.title,
    required this.items,
  });

  final String title;
  final List<String> items;
}
