import 'package:flutter/foundation.dart';

@immutable
class Folder {
  Folder({
    required this.id,
    required this.name,
    required this.createdAt,
    this.parentId,
    this.icon,
    this.color,
  }) : assert(name.trim().isNotEmpty, 'Folder name cannot be empty');

  /// Adding a field to [Folder] means adding its name here and to the field
  /// switch in `export_codec.dart`; the export then fails loudly instead of
  /// dropping the field from a backup.
  static const List<String> fieldNames = [
    'id',
    'name',
    'createdAt',
    'parentId',
    'icon',
    'color',
  ];

  final String id;
  final String name;
  final DateTime createdAt;

  /// Parent folder id, or null for a top-level folder.
  ///
  /// Nesting is capped at one level: a folder with a [parentId] cannot be a
  /// parent itself.
  final String? parentId;

  /// Key from `folderIconOptions`, or `null` for the default folder icon.
  final String? icon;

  /// Hex string such as `'#AB47BC'`, or `null` for the default tint.
  final String? color;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Folder && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  Folder copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    String? parentId,
    String? icon,
    String? color,
    bool clearParent = false,
    bool clearIcon = false,
    bool clearColor = false,
  }) {
    return Folder(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      icon: clearIcon ? null : (icon ?? this.icon),
      color: clearColor ? null : (color ?? this.color),
    );
  }
}
