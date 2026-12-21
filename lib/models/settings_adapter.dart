// Handwritten Hive TypeAdapter for Settings to avoid build_runner for now.
// Stored-field rules: see lib/services/schema_migrations.dart.
import 'package:fox/models/adapter_utils.dart';
import 'package:fox/models/settings.dart';
import 'package:hive_ce/hive.dart';

class SettingsAdapter extends TypeAdapter<Settings> {
  @override
  final int typeId = 2;

  /// Number of fields written by this version. Field 0 is the retired theme
  /// mode: it is written as `system` so older builds can still read the
  /// record, and ignored on read. Field 16 stores the standalone tags and
  /// field 17 the tag filter visibility flag.
  static const int fieldCount = 18;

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
      locale: readString(fields[1]),
      showTags: readBool(fields[2]) ?? true,
      alternatingColors: readBool(fields[3]) ?? false,
      fabAnimation: readBool(fields[4]) ?? true,
      showContent: readBool(fields[5]) ?? true,
      sortBy: readString(fields[6]) ?? 'dateDesc',
      accentColor: readString(fields[7]),
      searchScope: readString(fields[8]) ?? 'all',
      selectedFolderId: readString(fields[9]),
      folderSorts: _readFolderSorts(fields[10]),
      density: readString(fields[11]) == Settings.compact
          ? Settings.compact
          : Settings.comfortable,
      hapticsEnabled: readBool(fields[12]) ?? true,
      includeArchived: readBool(fields[13]) ?? false,
      onboardingComplete: readBool(fields[14]) ?? false,
      swipeHintShown: readBool(fields[15]) ?? false,
      standaloneTags: readStringList(fields[16]),
      showTagFilter: readBool(fields[17]) ?? true,
    );
  }

  @override
  void write(BinaryWriter writer, Settings obj) {
    writer.writeByte(fieldCount);
    writer.writeByte(0);
    writer.write('system');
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
    writer.writeByte(11);
    writer.write(obj.density);
    writer.writeByte(12);
    writer.write(obj.hapticsEnabled);
    writer.writeByte(13);
    writer.write(obj.includeArchived);
    writer.writeByte(14);
    writer.write(obj.onboardingComplete);
    writer.writeByte(15);
    writer.write(obj.swipeHintShown);
    writer.writeByte(16);
    writer.write(obj.standaloneTags);
    writer.writeByte(17);
    writer.write(obj.showTagFilter);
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
