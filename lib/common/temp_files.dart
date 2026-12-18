import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'system.dart';

/// Decrypted copies of vault files, made only to hand one to another app
/// ("Open with", Share), and the plain files a zip is read through. They
/// live in the app's private cache and are removed when the vault locks and
/// when the app starts.
class TempFiles {
  TempFiles([Future<Directory> Function()? cache])
    : _cache = cache ?? getTemporaryDirectory;

  final Future<Directory> Function() _cache;

  /// The folder Android's FileProvider may hand out (`file_paths.xml`).
  static const folder = 'opened';

  /// Where a vault zip is decrypted to be read, and where a file from a zip
  /// waits on its way into the vault. Not in [folder]: nothing here is
  /// ever handed to another app.
  static const workFolder = 'archives';

  /// share_plus keeps its own copy of what it shares here.
  static const _shareFolder = 'share_plus';

  /// A new, empty place for a file called [name]. Each gets a folder of its
  /// own, so the other app sees the real name.
  Future<File> create(String name) => _place(folder, name);

  /// A new, empty place for a file only this app reads (see [workFolder]).
  Future<File> work(String name) => _place(workFolder, name);

  Future<File> _place(String under, String name) async {
    final dir = Directory(
      p.join((await _cache()).path, under, const Uuid().v4()),
    );
    await dir.create(recursive: true);
    return File(p.join(dir.path, p.basename(name)));
  }

  /// Removes [file], made by [create] or [work], with its own folder.
  Future<void> discard(File file) async {
    try {
      await file.parent.delete(recursive: true);
    } on FileSystemException {
      // Gone already, or in use: gone at the next lock or start.
    }
  }

  /// Removes every decrypted copy.
  Future<void> clear() async {
    final cache = (await _cache()).path;
    for (final name in const [folder, workFolder, _shareFolder]) {
      final dir = Directory(p.join(cache, name));
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
      } on FileSystemException {
        // In use by another app right now: gone at the next lock or start.
      }
    }
  }
}

final tempFilesProvider = Provider<TempFiles>((ref) => TempFiles());

/// Removes every copy of a file that sits unencrypted in the app's cache:
/// the decrypted copies handed to other apps, and the copies the system's
/// file chooser made of files on their way into the vault. An import
/// clears its own chooser copies when it ends, but if Android stops the
/// app in the middle of one they stay behind, so this runs when the app
/// starts, when the vault locks and on sign-out.
final clearPlainCopiesProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await Future.wait([
      ref.read(tempFilesProvider).clear(),
      ref.read(fileChooserProvider).clear().catchError((Object _) {}),
    ]);
  },
);
