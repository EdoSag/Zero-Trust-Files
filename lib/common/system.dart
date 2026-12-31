import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// A file chosen in the system's file chooser. [open] reads it as a
/// stream, so a large file is never in memory at once.
typedef PickedFile = ({String name, Stream<List<int>> Function() open});

/// The system's file chooser. Overridable in tests.
abstract class FileChooser {
  Future<List<PickedFile>> pick();

  /// Removes the copies the chooser made in the app's cache. Called once
  /// the picked files are in the vault, so no decrypted copy stays behind.
  Future<void> clear();
}

class SystemFileChooser implements FileChooser {
  const SystemFileChooser();

  @override
  Future<List<PickedFile>> pick() async => [
    for (final f in await FilePicker.pickFiles())
      (name: f.name, open: f.readAsByteStream),
  ];

  @override
  Future<void> clear() => FilePicker.clearTemporaryFiles();
}

final fileChooserProvider = Provider<FileChooser>(
  (ref) => const SystemFileChooser(),
);

/// Shows the system's share sheet for the files at [paths].
typedef ShareFiles = Future<void> Function(List<String> paths);

final shareFilesProvider = Provider<ShareFiles>(
  (ref) => (paths) async {
    await SharePlus.instance.share(
      ShareParams(files: [for (final path in paths) XFile(path)]),
    );
  },
);
