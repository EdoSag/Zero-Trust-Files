import 'dart:io';

import 'package:path/path.dart' as p;

import '../common/names.dart';

/// One folder or file in the phone's storage.
class PhoneEntry {
  const PhoneEntry({
    required this.path,
    required this.isFolder,
    required this.size,
    required this.modified,
  });

  final String path;
  final bool isFolder;

  /// Bytes; 0 for a folder.
  final int size;
  final DateTime modified;

  String get name => p.basename(path);
  bool get hidden => name.startsWith('.');
}

/// A name that is already used where it was asked for.
class NameTaken implements Exception {
  const NameTaken(this.name);
  final String name;
}

/// A path outside the storage this app shows.
class OutsideStorage implements Exception {
  const OutsideStorage(this.path);
  final String path;
}

/// A folder moved or copied into itself.
class IntoItself implements Exception {
  const IntoItself();
}

/// The phone's shared storage under [root] (on Android, the folder with
/// Download, Documents, DCIM…). Everything goes through plain files, so it
/// needs Android's "All files access"; nothing here leaves [root].
class PhoneStorage {
  PhoneStorage(String root) : root = p.normalize(root);

  final String root;

  bool contains(String path) {
    final n = p.normalize(path);
    return n == root || p.isWithin(root, n);
  }

  String _checked(String path) {
    final n = p.normalize(path);
    if (!contains(n)) throw OutsideStorage(path);
    return n;
  }

  /// The folders from [root] down to [path], [root] first.
  List<String> pathTo(String path) {
    final n = _checked(path);
    final out = <String>[n];
    var at = n;
    while (at != root) {
      at = p.dirname(at);
      out.add(at);
    }
    return out.reversed.toList();
  }

  /// What is directly in [path]. Entries that can't be read (a broken
  /// link, a folder Android keeps closed) are left out.
  Future<List<PhoneEntry>> list(String path, {bool hidden = false}) async {
    final dir = Directory(_checked(path));
    final out = <PhoneEntry>[];
    await for (final e in dir.list(followLinks: false)) {
      final entry = await _entry(e);
      if (entry != null && (hidden || !entry.hidden)) out.add(entry);
    }
    return out;
  }

  Future<PhoneEntry?> _entry(FileSystemEntity e) async {
    try {
      final stat = await e.stat();
      return switch (stat.type) {
        FileSystemEntityType.directory => PhoneEntry(
          path: e.path,
          isFolder: true,
          size: 0,
          modified: stat.modified,
        ),
        FileSystemEntityType.file => PhoneEntry(
          path: e.path,
          isFolder: false,
          size: stat.size,
          modified: stat.modified,
        ),
        _ => null,
      };
    } on FileSystemException {
      return null;
    }
  }

  /// The entry at [path], or null when nothing readable is there.
  Future<PhoneEntry?> entry(String path) async {
    final n = _checked(path);
    return switch (await FileSystemEntity.type(n, followLinks: false)) {
      FileSystemEntityType.directory => _entry(Directory(n)),
      FileSystemEntityType.file => _entry(File(n)),
      _ => null,
    };
  }

  /// Files and folders under [path], at any depth, whose name contains
  /// [query]. Stops after [limit]. Hidden folders are not searched unless
  /// [hidden], and folders that can't be read are skipped.
  Future<List<PhoneEntry>> search(
    String path,
    String query, {
    bool hidden = false,
    int limit = 300,
  }) async {
    final q = query.trim().toLowerCase();
    final out = <PhoneEntry>[];
    if (q.isEmpty) return out;
    final queue = <String>[_checked(path)];
    while (queue.isNotEmpty && out.length < limit) {
      final at = queue.removeLast();
      final List<PhoneEntry> entries;
      try {
        entries = await list(at, hidden: hidden);
      } on FileSystemException {
        continue;
      }
      for (final e in entries) {
        if (e.isFolder) queue.add(e.path);
        if (e.name.toLowerCase().contains(q)) {
          out.add(e);
          if (out.length >= limit) break;
        }
      }
    }
    return out;
  }

  Future<Set<String>> _namesIn(String folder) async => {
    await for (final e in Directory(folder).list(followLinks: false))
      p.basename(e.path),
  };

  bool _taken(Set<String> names, String name) =>
      names.any((n) => n.toLowerCase() == name.toLowerCase());

  /// Makes a new folder [name] in [parent]. Throws [NameTaken].
  Future<String> createFolder(String parent, String name) async {
    final folder = _checked(parent);
    final n = name.trim();
    if (_taken(await _namesIn(folder), n)) throw NameTaken(n);
    final path = _checked(p.join(folder, n));
    await Directory(path).create();
    return path;
  }

  /// Renames the file or folder at [path]. Throws [NameTaken].
  Future<String> rename(String path, String newName) async {
    final from = _checked(path);
    if (from == root) throw OutsideStorage(path);
    final n = newName.trim();
    final folder = p.dirname(from);
    final to = _checked(p.join(folder, n));
    if (to == from) return from;
    // "Report.pdf" to "report.pdf" is the same name to the phone, and fine.
    final others = (await _namesIn(folder))..remove(p.basename(from));
    if (_taken(others, n)) throw NameTaken(n);
    return _renameEntity(from, to);
  }

  Future<String> _renameEntity(String from, String to) async =>
      await FileSystemEntity.isDirectory(from)
      ? (await Directory(from).rename(to)).path
      : (await File(from).rename(to)).path;

  /// Deletes the file at [path], or the folder with everything in it.
  Future<void> delete(String path) async {
    final n = _checked(path);
    if (n == root) throw OutsideStorage(path);
    if (await FileSystemEntity.isDirectory(n)) {
      await Directory(n).delete(recursive: true);
    } else {
      await File(n).delete();
    }
  }

  Future<String> _target(String from, String toFolder) async {
    final folder = _checked(toFolder);
    if (folder == from || p.isWithin(from, folder)) throw const IntoItself();
    final name = uniqueName(p.basename(from), await _namesIn(folder));
    return p.join(folder, name);
  }

  /// Copies the file or folder at [path] into [toFolder]; a name already
  /// there gets " (2)". Returns the copy's path.
  Future<String> copy(String path, String toFolder) async {
    final from = _checked(path);
    final to = await _target(from, toFolder);
    await _copyEntity(from, to);
    return to;
  }

  Future<void> _copyEntity(String from, String to) async {
    if (await FileSystemEntity.isDirectory(from)) {
      await Directory(to).create();
      await for (final e in Directory(from).list(followLinks: false)) {
        final type = await FileSystemEntity.type(e.path, followLinks: false);
        if (type == FileSystemEntityType.directory ||
            type == FileSystemEntityType.file) {
          await _copyEntity(e.path, p.join(to, p.basename(e.path)));
        }
      }
    } else {
      await File(from).copy(to);
    }
  }

  /// Moves the file or folder at [path] into [toFolder]. Returns its new
  /// path; the same path when it is already there.
  Future<String> move(String path, String toFolder) async {
    final from = _checked(path);
    if (from == root) throw OutsideStorage(path);
    if (p.dirname(from) == _checked(toFolder)) return from;
    final to = await _target(from, toFolder);
    try {
      return await _renameEntity(from, to);
    } on FileSystemException {
      // Another storage volume: copy across, then remove the original.
      await _copyEntity(from, to);
      await delete(from);
      return to;
    }
  }

  /// A path for a new file called [name] in [folder] that overwrites
  /// nothing.
  Future<String> freePath(String folder, String name) async {
    final f = _checked(folder);
    return p.join(f, uniqueName(name, await _namesIn(f)));
  }
}
