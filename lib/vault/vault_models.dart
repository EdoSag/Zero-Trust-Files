import 'package:zero_trust_core/zero_trust_core.dart';

/// A folder in the vault. Folders are items of their own, so an empty
/// folder exists and renaming one touches one item, not every file in it.
class VaultFolder {
  const VaultFolder({
    required this.id,
    required this.name,
    this.parentId,
    required this.createdAt,
  });

  static VaultFolder fromJson(String id, Map<String, Object?> json) =>
      VaultFolder(
        id: id,
        name: _text(json['name']) ?? '',
        parentId: _text(json['parent']),
        createdAt: _date(json['created']),
      );

  final String id;
  final String name;

  /// The folder this one is in. Null: the top of the vault.
  final String? parentId;
  final DateTime createdAt;

  /// Every field, null where there is none, so a cleared value syncs.
  Map<String, Object?> toJson() => {
    'name': name,
    'parent': parentId,
    'created': createdAt.millisecondsSinceEpoch,
  };

  VaultFolder copyWith({String? name, String? Function()? parentId}) =>
      VaultFolder(
        id: id,
        name: name ?? this.name,
        parentId: parentId != null ? parentId() : this.parentId,
        createdAt: createdAt,
      );
}

/// A file in the vault. Its bytes are kept apart from the item, encrypted
/// in [parts]: a file larger than one part is cut into several, each with
/// its own key, and joined again in order when read.
class VaultFile {
  const VaultFile({
    required this.id,
    required this.name,
    this.parentId,
    required this.size,
    this.mimeType,
    required this.parts,
    required this.addedAt,
    this.modifiedAt,
  });

  static VaultFile fromJson(String id, Map<String, Object?> json) => VaultFile(
    id: id,
    name: _text(json['name']) ?? '',
    parentId: _text(json['parent']),
    size: switch (json['size']) {
      final num n => n.toInt(),
      _ => 0,
    },
    mimeType: _text(json['mime']),
    parts: _parts(json['parts']),
    addedAt: _date(json['created']),
    modifiedAt: json['modified'] == null ? null : _date(json['modified']),
  );

  final String id;
  final String name;

  /// The folder this file is in. Null: the top of the vault.
  final String? parentId;

  /// The whole file's size in bytes.
  final int size;
  final String? mimeType;
  final List<ZtAttachmentRef> parts;

  /// When it was put into the vault.
  final DateTime addedAt;

  /// The file's own "last changed" date, when it came with one.
  final DateTime? modifiedAt;

  /// The date lists show and sort by.
  DateTime get date => modifiedAt ?? addedAt;

  Map<String, Object?> toJson() => {
    'name': name,
    'parent': parentId,
    'size': size,
    'mime': mimeType,
    'parts': [for (final p in parts) p.toJson()],
    'created': addedAt.millisecondsSinceEpoch,
    'modified': modifiedAt?.millisecondsSinceEpoch,
  };

  VaultFile copyWith({String? name, String? Function()? parentId}) => VaultFile(
    id: id,
    name: name ?? this.name,
    parentId: parentId != null ? parentId() : this.parentId,
    size: size,
    mimeType: mimeType,
    parts: parts,
    addedAt: addedAt,
    modifiedAt: modifiedAt,
  );
}

DateTime _date(Object? ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms is num ? ms.toInt() : 0);

String? _text(Object? value) => value is String ? value : null;

/// The parts in order, or none at all when any of them can't be read:
/// joining the rest would hand back a wrong file as if it were whole.
List<ZtAttachmentRef> _parts(Object? value) {
  if (value is! List) return const [];
  try {
    return [
      for (final p in value)
        ZtAttachmentRef.fromJson((p as Map).cast<String, Object?>()),
    ];
  } on Object {
    return const [];
  }
}
