import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../common/temp_files.dart';
import '../phone/phone_storage.dart';
import '../vault/vault_models.dart';
import '../vault/vault_store.dart';
import '../common/names.dart';
import 'zip_reader.dart';
import 'zip_tree.dart';

/// Reading and writing zips, off the screen's thread: the codec is
/// synchronous, so each job runs in an isolate of its own.
class ZipFiles {
  const ZipFiles();

  Future<ZipTree> open(String path) async => ZipTree.of(await _list(path));

  /// The whole of [item], for the viewer.
  Future<Uint8List> read(String path, ZipItem item, {required int maxBytes}) =>
      _read(path, item.index, maxBytes);

  /// Unpacks each (entry index, target file) of [plan]. [onProgress] hears
  /// the bytes written so far.
  Future<void> extract(
    String path,
    List<(int, String)> plan, {
    void Function(int bytes)? onProgress,
  }) async {
    final port = ReceivePort();
    final sub = port.listen((m) {
      if (m is int) onProgress?.call(m);
    });
    try {
      await _extract(path, plan, port.sendPort);
    } finally {
      await sub.cancel();
      port.close();
    }
  }

  /// Packs the file or folder at [source] into a new zip at [target].
  Future<void> create(String source, String target) => _create(source, target);
}

// Top-level, so each closure sent to an isolate holds only its arguments:
// a closure made inside a method would carry the method's other locals
// (and through them the screen) along, which can't be sent.
Future<List<ZipItem>> _list(String path) =>
    Isolate.run(() => readZipItems(path));

Future<Uint8List> _read(String path, int index, int maxBytes) =>
    Isolate.run(() => readZipItem(path, index, maxBytes: maxBytes));

Future<void> _extract(String path, List<(int, String)> plan, SendPort send) =>
    Isolate.run(() => extractZipItems(path, plan, progress: send));

Future<void> _create(String source, String target) =>
    Isolate.run(() => createZip(source, target));

final zipFilesProvider = Provider<ZipFiles>((ref) => const ZipFiles());

/// "photos" for "photos.zip": the folder an "Extract all" makes. A name
/// that can't be a folder, like the "." of "..zip", becomes "Archive", so
/// extraction never lands in an existing folder or its parent.
String zipBaseName(String zipName) {
  final base = p.basenameWithoutExtension(zipName).trim();
  return nameProblem(base) == null ? base : 'Archive';
}

/// What an extraction made, and the password-protected files it left out.
typedef Extracted = ({String name, int lockedLeftOut});

({List<(List<String>, ZipNode)> files, List<List<String>> folders, int locked})
_plan(ZipNode node) {
  final contents = node.contents();
  final files = [
    for (final f in contents.files)
      if (!f.$2.item!.locked) f,
  ];
  checkExtraction([for (final f in files) f.$2.item!]);
  if (files.isEmpty && contents.files.isNotEmpty) {
    throw const ZipItemLocked();
  }
  return (
    files: files,
    folders: contents.folders,
    locked: contents.files.length - files.length,
  );
}

/// Unpacks [node] of the zip at [zipPath] into the phone folder [toFolder]:
/// the top of the zip as a new folder named after it, a folder or file
/// under its own name. A name already used there gets " (2)". If anything
/// fails, what this made is removed again.
Future<Extracted> extractToPhone({
  required ZipFiles zips,
  required PhoneStorage storage,
  required String zipPath,
  required String zipName,
  required ZipNode node,
  required String toFolder,
  void Function(int bytes)? onProgress,
}) async {
  final plan = _plan(node);
  final isTop = node.parent == null;
  final base = await storage.freePath(
    toFolder,
    isTop ? zipBaseName(zipName) : node.name,
  );
  String inside(List<String> rel) {
    final path = rel.isEmpty ? base : p.joinAll([base, ...rel]);
    // The names were made safe in ZipTree; this only makes sure.
    if (!storage.contains(path) || (path != base && !p.isWithin(base, path))) {
      throw const ZipUnreadable();
    }
    return path;
  }

  try {
    if (node.isFolder) {
      await Directory(base).create();
      for (final folder in plan.folders) {
        await Directory(inside(folder)).create(recursive: true);
      }
    }
    await zips.extract(zipPath, [
      for (final (rel, file) in plan.files) (file.item!.index, inside(rel)),
    ], onProgress: onProgress);
  } on Object {
    await _remove(base);
    rethrow;
  }
  return (name: p.basename(base), lockedLeftOut: plan.locked);
}

Future<void> _remove(String path) async {
  try {
    switch (await FileSystemEntity.type(path, followLinks: false)) {
      case FileSystemEntityType.directory:
        await Directory(path).delete(recursive: true);
      case FileSystemEntityType.file:
        await File(path).delete();
      default:
    }
  } on FileSystemException {
    // Nothing more to do: the error that brought us here is reported.
  }
}

/// Unpacks [node] of the zip at [zipPath] into the vault folder
/// [parentId], encrypting each file as it comes out. A file waits, plain,
/// in the app's private cache only between being unpacked and encrypted,
/// and is removed right after. If anything fails, what this added is
/// removed again.
Future<Extracted> extractToVault({
  required ZipFiles zips,
  required VaultRepository repo,
  required TempFiles temp,
  required String zipPath,
  required String zipName,
  required ZipNode node,
  required String? parentId,
  void Function(int bytes)? onProgress,
}) async {
  final plan = _plan(node);
  final isTop = node.parent == null;
  VaultFolder? baseFolder;
  final added = <Future<void> Function()>[];
  try {
    final ids = <String, String?>{'': parentId};
    if (node.isFolder) {
      final base = await repo.createFolder(
        isTop ? zipBaseName(zipName) : node.name,
        parentId: parentId,
      );
      baseFolder = base;
      ids[''] = base.id;
      // Parents come before what is inside them.
      for (final folder in plan.folders) {
        final made = await repo.createFolder(
          folder.last,
          parentId: ids[folder.sublist(0, folder.length - 1).join('/')],
        );
        ids[folder.join('/')] = made.id;
      }
    }
    var before = 0;
    for (final (rel, file) in plan.files) {
      final item = file.item!;
      final plain = await temp.work(file.name);
      try {
        await zips.extract(zipPath, [(item.index, plain.path)]);
        final saved = await repo.addFile(
          name: file.name,
          parentId: rel.length > 1
              ? ids[rel.sublist(0, rel.length - 1).join('/')]
              : ids[''],
          data: plain.openRead(),
          modified: item.modified,
          onProgress: (bytes) => onProgress?.call(before + bytes),
        );
        if (!node.isFolder) added.add(() => repo.deleteFile(saved));
      } finally {
        await temp.discard(plain);
      }
      before += item.size;
    }
  } on Object {
    try {
      if (baseFolder != null) await repo.deleteFolder(baseFolder);
      for (final undo in added) {
        await undo();
      }
    } on Object {
      // The error that brought us here is the one to report.
    }
    rethrow;
  }
  return (
    name: isTop ? zipBaseName(zipName) : node.name,
    lockedLeftOut: plan.locked,
  );
}
