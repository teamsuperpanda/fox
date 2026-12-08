// Handwritten Hive TypeAdapter for Settings to avoid build_runner for now.
import 'package:fox/models/settings.dart';
import 'package:hive_ce/hive.dart';

class SettingsAdapter extends TypeAdapter<Settings> {
  @override
  final int typeId = 2;

  /// Number of fields written by this version. Append at this index next.
  static const int fieldCount = 11;

  /// Reads the per-folder sort map without trusting its runtime type.
  Map<String, String> _readFolderSorts(Object? value) {
    if (value is! Map) return const <String, String>{};
    return {
      for (final entry in value.entries)
        entry.key.toString(): entry.value.toString(),
    };
  }

  @override
  Settings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{};
    for (var i = 0; i < numOfFields; i++) {
      final field = reader.readByte();
      fields[field] = reader.read();
    }
    return Settings(
      themeMode: fields[0] as String? ?? 'system',
      locale: fields[1] as String?,
      showTags: fields[2] as bool? ?? true,
      alternatingColors: fields[3] as bool? ?? false,
      fabAnimation: fields[4] as bool? ?? true,
      showContent: fields[5] as bool? ?? true,
      sortBy: fields[6] as String? ?? 'dateDesc',
      accentColor: fields[7] as String?,
      searchScope: fields[8] as String? ?? 'all',
      selectedFolderId: fields[9] is String ? fields[9] as String : null,
      folderSorts: _readFolderSorts(fields[10]),
    );
  }

  @override
  void write(BinaryWriter writer, Settings obj) {
    writer.writeByte(fieldCount); // Number of fields
    writer.writeByte(0);
    writer.write(obj.themeMode);
    writer.writeByte(1);
    writer.write(obj.locale);
    writer.writeByte(2);
    writer.write(obj.showTags);
    writer.writeByte(3);
    writer.write(obj.alternatingColors);
    writer.writeByte(4);
    writer.write(obj.fabAnimation);
    writer.writeByte(5);
    writer.write(obj.showContent);
    writer.writeByte(6);
    writer.write(obj.sortBy);
    writer.writeByte(7);
    writer.write(obj.accentColor);
    writer.writeByte(8);
    writer.write(obj.searchScope);
    writer.writeByte(9);
    writer.write(obj.selectedFolderId);
    writer.writeByte(10);
    writer.write(obj.folderSorts);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
