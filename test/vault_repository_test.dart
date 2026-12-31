import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/testing.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_files/vault/vault_models.dart';
import 'package:zerotrust_files/vault/vault_store.dart';

import 'support/files_device.dart';

Stream<List<int>> bytes(List<int> data, {int chunk = 5}) async* {
  for (var i = 0; i < data.length; i += chunk) {
    yield data.sublist(i, i + chunk > data.length ? data.length : i + chunk);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSyncBackend server;
  late InMemoryAttachmentBackend cloud;
  late Device phone;
  late Device tablet;

  setUp(() async {
    server = FakeSyncBackend();
    cloud = InMemoryAttachmentBackend();
    phone = Device('phone', server, files: cloud);
    tablet = Device('tablet', server, files: cloud);
    await phone.unlock();
    await tablet.unlock();
  });

  tearDown(() {
    phone.container.dispose();
    tablet.container.dispose();
  });

  final letter = utf8.encode('Dear landlord, the boiler is broken again.');

  test('a file comes back byte for byte, cut into parts on the way', () async {
    final progress = <int>[];
    final file = await phone.repo.addFile(
      name: 'letter.txt',
      data: bytes(letter),
      modified: DateTime(2026, 3, 1),
      onProgress: progress.add,
    );

    expect(file.size, letter.length);
    expect(file.mimeType, 'text/plain');
    expect(file.modifiedAt, DateTime(2026, 3, 1));
    // 8-byte parts in these tests.
    expect(file.parts.length, (letter.length / 8).ceil());
    expect(progress.last, letter.length);
    expect(await phone.repo.readAll(file), letter);

    final tree = await phone.repo.tree();
    expect(tree.filesIn(null).single.name, 'letter.txt');
  });

  test('an empty file is a file with no parts', () async {
    final file = await phone.repo.addFile(
      name: 'empty.txt',
      data: const Stream.empty(),
    );
    expect(file.size, 0);
    expect(file.parts, isEmpty);
    expect(await phone.repo.readAll(file), isEmpty);
  });

  test('a second file of the same name keeps both', () async {
    await phone.repo.addFile(name: 'scan.pdf', data: bytes([1, 2, 3]));
    final second = await phone.repo.addFile(
      name: 'scan.pdf',
      data: bytes([4, 5, 6]),
    );
    expect(second.name, 'scan (2).pdf');

    final folder = await phone.repo.createFolder('scan (2).pdf');
    expect(folder.name, 'scan (2) (2).pdf');
  });

  test(
    'folders: create inside, rename, and a taken name gets a number',
    () async {
      final docs = await phone.repo.createFolder('Docs');
      final taxes = await phone.repo.createFolder('Taxes', parentId: docs.id);
      await phone.repo.createFolder('Old', parentId: docs.id);

      await phone.repo.renameFolder(taxes, 'Old');
      var tree = await phone.repo.tree();
      expect(tree.foldersIn(docs.id).map((f) => f.name).toSet(), {
        'Old',
        'Old (2)',
      });

      // Renaming to its own name is not a clash with itself.
      await phone.repo.renameFolder(docs, 'Docs');
      tree = await phone.repo.tree();
      expect(tree.foldersIn(null).single.name, 'Docs');
    },
  );

  test('renaming a file keeps its bytes', () async {
    final file = await phone.repo.addFile(name: 'a.txt', data: bytes(letter));
    await phone.repo.renameFile(file, 'letter to landlord.txt');

    final renamed = (await phone.repo.tree()).files.single;
    expect(renamed.name, 'letter to landlord.txt');
    expect(renamed.id, file.id);
    expect(await phone.repo.readAll(renamed), letter);
  });

  test('moving: into a folder, back to the top, never into itself', () async {
    final a = await phone.repo.createFolder('A');
    final b = await phone.repo.createFolder('B', parentId: a.id);
    final file = await phone.repo.addFile(name: 'x.txt', data: bytes([1]));

    await phone.repo.moveFile(file, b.id);
    var tree = await phone.repo.tree();
    expect(tree.filesIn(b.id).single.id, file.id);

    await phone.repo.moveFile(tree.files.single, null);
    tree = await phone.repo.tree();
    expect(tree.filesIn(null).single.id, file.id);

    expect(
      () => phone.repo.moveFolder(a, b.id),
      throwsA(isA<MoveIntoItself>()),
    );
    expect(
      () => phone.repo.moveFolder(a, a.id),
      throwsA(isA<MoveIntoItself>()),
    );

    await phone.repo.moveFolder(b, null);
    tree = await phone.repo.tree();
    expect(tree.foldersIn(null).map((f) => f.name).toSet(), {'A', 'B'});
  });

  test('moving next to a same-named item renames the one that moved', () async {
    final a = await phone.repo.createFolder('A');
    await phone.repo.addFile(name: 'x.txt', data: bytes([1]), parentId: a.id);
    final top = await phone.repo.addFile(name: 'x.txt', data: bytes([2]));

    await phone.repo.moveFile(top, a.id);
    final tree = await phone.repo.tree();
    expect(tree.filesIn(a.id).map((f) => f.name).toSet(), {
      'x.txt',
      'x (2).txt',
    });
  });

  test('deleting a file removes its encrypted bytes too', () async {
    final file = await phone.repo.addFile(name: 'a.txt', data: bytes(letter));
    await phone.sync();
    final attachments = await phone.container.read(
      ztAttachmentsProvider.future,
    );
    await attachments.flush();
    expect(cloud.files, isNotEmpty);

    await phone.repo.deleteFile(file);
    await phone.sync();

    expect((await phone.repo.tree()).files, isEmpty);
    expect(cloud.files, isEmpty);
  });

  test(
    'deleting a folder deletes everything under it, and nothing else',
    () async {
      final a = await phone.repo.createFolder('A');
      final b = await phone.repo.createFolder('B', parentId: a.id);
      await phone.repo.addFile(
        name: 'deep.txt',
        data: bytes([1]),
        parentId: b.id,
      );
      await phone.repo.addFile(
        name: 'in a.txt',
        data: bytes([2]),
        parentId: a.id,
      );
      final keep = await phone.repo.addFile(name: 'keep.txt', data: bytes([3]));
      await phone.repo.createFolder('Other');

      await phone.repo.deleteFolder(a);

      final tree = await phone.repo.tree();
      expect(tree.folders.map((f) => f.name), ['Other']);
      expect(tree.files.single.id, keep.id);
    },
  );

  test('a file added on the phone opens on the tablet', () async {
    final docs = await phone.repo.createFolder('Docs');
    await phone.repo.addFile(
      name: 'letter.txt',
      data: bytes(letter),
      parentId: docs.id,
    );
    await phone.sync();
    await (await phone.container.read(ztAttachmentsProvider.future)).flush();
    await tablet.sync();

    final tree = await tablet.repo.tree();
    final folder = tree.foldersIn(null).single;
    expect(folder.name, 'Docs');
    final file = tree.filesIn(folder.id).single;
    expect(file.name, 'letter.txt');
    expect(await tablet.repo.readAll(file), letter);
  });

  test('the server holds no name and no content it can read', () async {
    await phone.repo.createFolder('Divorce papers');
    await phone.repo.addFile(name: 'settlement.txt', data: bytes(letter));
    await phone.sync();
    await (await phone.container.read(ztAttachmentsProvider.future)).flush();

    final seen = StringBuffer();
    for (final row in server.rows.values) {
      seen
        ..write(row.itemId)
        ..write(latin1.decode(row.dataBlob ?? const [], allowInvalid: true));
    }
    for (final object in cloud.files.values) {
      seen.write(latin1.decode(object, allowInvalid: true));
    }
    final all = seen.toString();
    expect(server.rows, isNotEmpty);
    expect(cloud.files, isNotEmpty);
    expect(all, isNot(contains('Divorce')));
    expect(all, isNot(contains('settlement')));
    expect(all, isNot(contains('landlord')));
    expect(all, isNot(contains('boiler')));
  });

  test('exporting writes the decrypted file to disk', () async {
    final dir = await Directory.systemTemp.createTemp('zt_files_export');
    addTearDown(() => dir.delete(recursive: true));
    final file = await phone.repo.addFile(name: 'a.txt', data: bytes(letter));

    final target = File('${dir.path}/out.txt');
    await phone.repo.exportTo(file, target);
    expect(await target.readAsBytes(), letter);
  });

  test(
    'a file with a missing part is refused, not handed back short',
    () async {
      final file = await phone.repo.addFile(name: 'a.txt', data: bytes(letter));
      final short = VaultFile(
        id: file.id,
        name: file.name,
        size: file.size,
        parts: file.parts.sublist(1),
        addedAt: file.addedAt,
      );

      expect(() => phone.repo.readAll(short), throwsA(isA<VaultFileDamaged>()));

      final dir = await Directory.systemTemp.createTemp('zt_files_export');
      addTearDown(() => dir.delete(recursive: true));
      final target = File('${dir.path}/out.txt');
      await expectLater(
        phone.repo.exportTo(short, target),
        throwsA(isA<VaultFileDamaged>()),
      );
      expect(await target.exists(), isFalse);
    },
  );

  test(
    'if adding fails partway, the parts already stored are removed',
    () async {
      Stream<List<int>> failing() async* {
        yield Uint8List(20);
        throw const FileSystemException('card pulled out');
      }

      await expectLater(
        phone.repo.addFile(name: 'big.bin', data: failing()),
        throwsA(isA<FileSystemException>()),
      );
      await phone.sync();
      final attachments = await phone.container.read(
        ztAttachmentsProvider.future,
      );
      await attachments.flush();

      expect((await phone.repo.tree()).files, isEmpty);
      expect(cloud.files, isEmpty);
    },
  );
}
