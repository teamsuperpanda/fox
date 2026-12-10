// Handwritten Hive TypeAdapter for Folder to avoid build_runner.
// Stored-field rules: see lib/services/schema_migrations.dart.
import 'package:fox/models/adapter_utils.dart';
import 'package:fox/models/folder.dart';
import 'package:hive_ce/hive.dart';

class FolderAdapter extends TypeAdapter<Folder> {
  @override
  final int typeId = 4;

  /// Number of fields written by this version. Append at this index next.
  static const int fieldCount = 6;

  /// Field indices of the options that may be unset. They are written only
  /// when present, so records from older builds stay readable.
  static const int _iconField = 4;
  static const int _colorField = 5;

  @override
  Folder read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{};
    for (var i = 0; i < numOfFields; i++) {
      final field = reader.readByte();
      fields[field] = reader.read();
    }
    final parentId = readString(fields[3]);
    return Folder(
      id: readString(fields[0]) ?? '',
      name: readString(fields[1]) ?? '',
      createdAt: readDate(fields[2]) ?? DateTime.fromMillisecondsSinceEpoch(0),
      parentId: parentId,
      icon: readString(fields[_iconField]),
      color: readString(fields[_colorField]),
    );
  }

  @override
  void write(BinaryWriter writer, Folder obj) {
    // Header count must match the pairs written below, or a reopen throws
    // "Not enough bytes available".
    final count = 4 + (obj.icon == null ? 0 : 1) + (obj.color == null ? 0 : 1);
    writer.writeByte(count);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.name);
    writer.writeByte(2);
    writer.write(obj.createdAt.millisecondsSinceEpoch);
    writer.writeByte(3);
    writer.write(obj.parentId);
    if (obj.icon != null) {
      writer.writeByte(_iconField);
      writer.write(obj.icon);
    }
    if (obj.color != null) {
      writer.writeByte(_colorField);
      writer.write(obj.color);
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FolderAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
