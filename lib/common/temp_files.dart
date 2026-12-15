import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Decrypted copies of vault files, made only to hand one to another app
/// ("Open with", Share). They live in the app's private cache and are
/// removed when the vault locks and when the app starts.
class TempFiles {
  TempFiles([Future<Directory> Function()? cache])
    : _cache = cache ?? getTemporaryDirectory;

  final Future<Directory> Function() _cache;

  /// The folder Android's FileProvider may hand out (`file_paths.xml`).
  static const folder = 'opened';

  /// share_plus keeps its own copy of what it shares here.
  static const _shareFolder = 'share_plus';

  /// A new, empty place for a file called [name]. Each gets a folder of its
  /// own, so the other app sees the real name.
  Future<File> create(String name) async {
    final dir = Directory(
      p.join((await _cache()).path, folder, const Uuid().v4()),
    );
    await dir.create(recursive: true);
    return File(p.join(dir.path, p.basename(name)));
  }

  /// Removes every decrypted copy.
  Future<void> clear() async {
    final cache = (await _cache()).path;
    for (final name in const [folder, _shareFolder]) {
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
