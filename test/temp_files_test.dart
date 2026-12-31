import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zerotrust_files/common/system.dart';
import 'package:zerotrust_files/common/temp_files.dart';

import 'support/files_device.dart';

void main() {
  late Directory cache;
  late TempFiles temp;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('zt-files-cache');
    temp = TempFiles(() async => cache);
  });

  tearDown(() async {
    if (await cache.exists()) await cache.delete(recursive: true);
  });

  test('each decrypted copy keeps its name, in a folder of its own', () async {
    final a = await temp.create('report.pdf');
    final b = await temp.create('report.pdf');

    expect(p.basename(a.path), 'report.pdf');
    expect(a.path, isNot(b.path));
    expect(p.isWithin(p.join(cache.path, TempFiles.folder), a.path), isTrue);
    expect(await a.parent.exists(), isTrue);
  });

  test('a name cannot place the copy somewhere else', () async {
    final f = await temp.create('../../outside.txt');
    expect(p.basename(f.path), 'outside.txt');
    expect(p.isWithin(p.join(cache.path, TempFiles.folder), f.path), isTrue);
  });

  test('clearing removes every decrypted copy, and nothing else', () async {
    final f = await temp.create('report.pdf');
    await f.writeAsString('secret');
    final shared = File(p.join(cache.path, 'share_plus', 'report.pdf'));
    await shared.create(recursive: true);
    final other = File(p.join(cache.path, 'keep.txt'));
    await other.writeAsString('keep');

    await temp.clear();

    expect(await f.exists(), isFalse);
    expect(
      await Directory(p.join(cache.path, TempFiles.folder)).exists(),
      isFalse,
    );
    expect(await shared.exists(), isFalse);
    expect(await other.exists(), isTrue);

    // Nothing to clear is fine too.
    await temp.clear();
  });

  test(
    'clearing plain copies also removes what an interrupted import left',
    () async {
      final copy = await temp.create('passport.pdf');
      await copy.writeAsString('not encrypted');
      final chooser = FakeFileChooser();
      final container = ProviderContainer(
        overrides: [
          tempFilesProvider.overrideWithValue(temp),
          fileChooserProvider.overrideWithValue(chooser),
        ],
      );
      addTearDown(container.dispose);

      await container.read(clearPlainCopiesProvider)();

      expect(await copy.exists(), isFalse);
      expect(chooser.cleared, 1);
    },
  );

  test('a chooser that fails to clean up does not stop the rest', () async {
    final copy = await temp.create('notes.txt');
    final container = ProviderContainer(
      overrides: [
        tempFilesProvider.overrideWithValue(temp),
        fileChooserProvider.overrideWithValue(_FailingChooser()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(clearPlainCopiesProvider)();

    expect(await copy.exists(), isFalse);
  });
}

class _FailingChooser extends FakeFileChooser {
  @override
  Future<void> clear() => Future.error(StateError('no cache folder'));
}
