// Tolerant field readers shared by the handwritten Hive adapters.
// A missing or wrongly typed field falls back to a default, so boxes from an
// older or newer build stay readable instead of throwing.

String? readString(Object? value) => value is String ? value : null;

bool? readBool(Object? value) => value is bool ? value : null;

int? readInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

DateTime? readDate(Object? value) {
  final millis = readInt(value);
  return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
}

List<String> readStringList(Object? value) {
  if (value is! List) return const [];
  return value.map((e) => e.toString()).toList(growable: false);
}
