import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zero_trust_core/testing.dart';
import 'package:zerotrust_files/archive/zip_files.dart';
import 'package:zerotrust_files/archive/zip_reader.dart';
import 'package:zerotrust_files/archive/zip_tree.dart';
import 'package:zerotrust_files/common/temp_files.dart';
import 'package:zerotrust_files/phone/phone_storage.dart';

import 'support/files_device.dart';

Uint8List zipOf(Map<String, Object> entries) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in entries.entries) {
    archive.add(switch (value) {
      String _ when key.endsWith('/') => ArchiveFile.directory(key),
      String s => ArchiveFile.string(key, s),
      List<int> b => ArchiveFile.bytes(key, b),
      ArchiveFile f => f,
      _ => throw ArgumentError(value),
    });
  }
  return ZipEncoder().encodeBytes(archive);
}

ZipItem item(
  String name, {
  int size = 1,
  int packed = 1,
  bool locked = false,
}) => ZipItem(
  index: 0,
  rawName: name,
  isFolder: name.endsWith('/'),
  size: size,
  compressedSize: packed,
  modified: null,
  locked: locked,
);

/// Writes [value] as 4 little-endian bytes at every header of [bytes]
/// that has [signature], [offset] bytes in.
void patch(Uint8List bytes, int signature, int offset, int value) {
  final data = ByteData.sublistView(bytes);
  for (var i = 0; i + 4 <= bytes.length; i++) {
    if (data.getUint32(i, Endian.little) == signature) {
      data.setUint32(i + offset, value, Endian.little);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  const zips = ZipFiles();

  setUp(() async => dir = await Directory.systemTemp.createTemp('zt-zip'));
  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<String> write(String name, List<int> bytes) async {
    final f = File(p.join(dir.path, name));
    await f.writeAsBytes(bytes);
    return f.path;
  }

  group('names inside a zip', () {
    test('ordinary names become folders and a file', () {
      expect(zipPathSegments('photos/2026/beach.jpg'), [
        'photos',
        '2026',
        'beach.jpg',
      ]);
      expect(zipPathSegments(r'docs\letter.txt'), ['docs', 'letter.txt']);
      expect(zipPathSegments('./a//b.txt'), ['a', 'b.txt']);
    });

    test('a name that climbs out or starts at the top is refused', () {
      expect(zipPathSegments('../evil.txt'), isNull);
      expect(zipPathSegments('a/../../evil.txt'), isNull);
      expect(zipPathSegments(r'..\evil.txt'), isNull);
      expect(zipPathSegments('/data/evil.txt'), isNull);
      expect(zipPathSegments(r'C:\evil.txt'), isNull);
      expect(zipPathSegments('a/${'x' * 250}.txt'), isNull);
    });

    test('characters phones refuse become "_"', () {
      expect(zipPathSegments('notes: what? <draft>.txt'), [
        'notes_ what_ _draft_.txt',
      ]);
      expect(zipPathSegments(' spaced .txt'), ['spaced .txt']);
    });

    test('duplicates and names that differ only in case are both kept', () {
      final tree = ZipTree.of([
        item('A.txt'),
        item('a.txt'),
        item('a.txt'),
        item('Docs/x.txt'),
        item('docs/y.txt'),
      ]);
      expect(tree.root.files.map((f) => f.name), [
        'A.txt',
        'a (2).txt',
        'a (3).txt',
      ]);
      // Folders that differ only in case are one folder.
      expect(tree.root.folders.single.files.map((f) => f.name), [
        'x.txt',
        'y.txt',
      ]);
    });

    test('many files of one name are numbered in order', () {
      final tree = ZipTree.of([
        item('a.txt'),
        item('a (2).txt'),
        for (var i = 0; i < 3; i++) item('a.txt'),
      ]);
      expect(tree.root.files.map((f) => f.name), [
        'a.txt',
        'a (2).txt',
        'a (3).txt',
        'a (4).txt',
        'a (5).txt',
      ]);
    });

    test('a big folder opens quickly', () {
      final watch = Stopwatch()..start();
      final tree = ZipTree.of([
        for (var i = 0; i < 20000; i++) item('f$i.txt'),
        for (var i = 0; i < 2000; i++) item('same.txt'),
      ]);
      expect(tree.root.files.length, 22000);
      expect(tree.root.files.last.name, 'same (2000).txt');
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('the folder for "Extract all" is never "." or ".."', () {
      expect(zipBaseName('photos.zip'), 'photos');
      expect(zipBaseName(' photos .zip'), 'photos');
      expect(zipBaseName('.zip'), '.zip');
      expect(zipBaseName('..zip'), 'Archive');
      expect(zipBaseName('...zip'), 'Archive');
      expect(zipBaseName('${'x' * 250}.zip'), 'Archive');
    });

    test('unsafe names and links are left out and counted', () {
      final tree = ZipTree.of([
        item('ok.txt'),
        item('../evil.txt'),
        const ZipItem(
          index: 2,
          rawName: 'link',
          isFolder: false,
          size: 4,
          compressedSize: 4,
          modified: null,
          link: true,
        ),
        item('secret.txt', locked: true),
      ]);
      expect(tree.leftOut, 2);
      expect(tree.locked, 1);
      expect(tree.root.files.map((f) => f.name), ['ok.txt', 'secret.txt']);
    });
  });

  group('limits', () {
    test('ordinary files pass', () {
      checkExtraction([
        item('a.jpg', size: 3 << 20, packed: 3 << 20),
        item('b.txt', size: 1 << 20, packed: 1000),
      ]);
    });

    test('an entry packed far beyond any real file is refused', () {
      expect(
        () => checkExtraction([item('bomb', size: 1 << 30, packed: 1 << 20)]),
        throwsA(isA<ZipTooLarge>()),
      );
    });

    test('more than the total limit is refused', () {
      expect(
        () => checkExtraction([
          for (var i = 0; i < 5; i++)
            item('f$i', size: 1 << 30, packed: 1 << 30),
        ]),
        throwsA(isA<ZipTooLarge>()),
      );
    });
  });

  group('reading', () {
    test('lists the entries and reads one back', () async {
      final path = await write(
        'a.zip',
        zipOf({
          'notes/': '',
          'notes/today.txt': 'Buy milk',
          'photo.bin': List.filled(5000, 7),
        }),
      );
      final tree = await zips.open(path);
      final notes = tree.folderAt(['notes'])!;
      final today = notes.child('today.txt')!;
      expect(tree.root.files.single.name, 'photo.bin');
      expect(today.item!.size, 8);
      expect(
        utf8.decode(await zips.read(path, today.item!, maxBytes: 100)),
        'Buy milk',
      );
      expect(
        () =>
            zips.read(path, tree.root.child('photo.bin')!.item!, maxBytes: 10),
        throwsA(isA<ZipTooLarge>()),
      );
    });

    test('a file that is not a zip, or is cut short, is unreadable', () async {
      final notZip = await write('x.zip', utf8.encode('hello, not a zip'));
      expect(() => zips.open(notZip), throwsA(isA<ZipUnreadable>()));

      final whole = zipOf({'a.txt': 'x' * 2000});
      final cut = await write('cut.zip', whole.sublist(0, whole.length ~/ 2));
      expect(() => zips.open(cut), throwsA(isA<ZipUnreadable>()));
    });

    test('an entry never unpacks to more than the zip says', () async {
      final bytes = zipOf({'big.txt': 'x' * 5000});
      // Claim 10 bytes, in the local and the central headers.
      patch(bytes, 0x04034b50, 22, 10);
      patch(bytes, 0x02014b50, 24, 10);
      final path = await write('lie.zip', bytes);
      final tree = await zips.open(path);
      final entry = tree.root.child('big.txt')!.item!;
      expect(entry.size, 10);
      final target = p.join(dir.path, 'out.txt');
      await expectLater(
        zips.extract(path, [(entry.index, target)]),
        throwsA(isA<ZipUnreadable>()),
      );
      expect(File(target).existsSync(), isFalse);
    });
  });

  group('extracting to the phone', () {
    late PhoneStorage storage;
    late String zipPath;

    setUp(() async {
      await Directory(
        p.join(dir.path, 'phone', 'Download'),
      ).create(recursive: true);
      storage = PhoneStorage(p.join(dir.path, 'phone'));
      zipPath = p.join(dir.path, 'phone', 'Download', 'trip.zip');
      await File(zipPath).writeAsBytes(
        zipOf({
          'trip/': '',
          'trip/empty/': '',
          'trip/day1/beach.txt': 'sand',
          'readme.txt': 'hello',
          '../../escape.txt': 'nope',
        }),
      );
    });

    test('all of it lands in a new folder named after the zip', () async {
      final tree = await zips.open(zipPath);
      final done = await extractToPhone(
        zips: zips,
        storage: storage,
        zipPath: zipPath,
        zipName: 'trip.zip',
        node: tree.root,
        toFolder: p.dirname(zipPath),
      );
      final out = p.join(p.dirname(zipPath), 'trip');
      expect(done.name, 'trip');
      expect(File(p.join(out, 'readme.txt')).readAsStringSync(), 'hello');
      expect(
        File(p.join(out, 'trip', 'day1', 'beach.txt')).readAsStringSync(),
        'sand',
      );
      expect(Directory(p.join(out, 'trip', 'empty')).existsSync(), isTrue);
      expect(File(p.join(dir.path, 'escape.txt')).existsSync(), isFalse);
      expect(
        File(p.join(dir.path, 'phone', 'escape.txt')).existsSync(),
        isFalse,
      );

      // Again: a second folder, nothing overwritten.
      final again = await extractToPhone(
        zips: zips,
        storage: storage,
        zipPath: zipPath,
        zipName: 'trip.zip',
        node: tree.root,
        toFolder: p.dirname(zipPath),
      );
      expect(again.name, 'trip (2)');
    });

    test('a zip named "..zip" goes into a new folder', () async {
      final odd = p.join(p.dirname(zipPath), '..zip');
      await File(zipPath).copy(odd);
      final tree = await zips.open(odd);
      final done = await extractToPhone(
        zips: zips,
        storage: storage,
        zipPath: odd,
        zipName: '..zip',
        node: tree.root,
        toFolder: p.dirname(odd),
      );
      expect(done.name, 'Archive');
      final out = p.join(p.dirname(odd), 'Archive');
      expect(File(p.join(out, 'readme.txt')).readAsStringSync(), 'hello');
      expect(File(p.join(p.dirname(odd), 'readme.txt')).existsSync(), isFalse);
      expect(File(p.join(storage.root, 'readme.txt')).existsSync(), isFalse);
    });

    test('one file comes out under its own name', () async {
      final tree = await zips.open(zipPath);
      final done = await extractToPhone(
        zips: zips,
        storage: storage,
        zipPath: zipPath,
        zipName: 'trip.zip',
        node: tree.folderAt(['trip', 'day1'])!.child('beach.txt')!,
        toFolder: storage.root,
      );
      expect(done.name, 'beach.txt');
      expect(
        File(p.join(storage.root, 'beach.txt')).readAsStringSync(),
        'sand',
      );
    });

    test('what a failed extraction made is removed again', () async {
      final tree = await zips.open(zipPath);
      await File(zipPath).writeAsBytes(utf8.encode('changed under us'));
      await expectLater(
        extractToPhone(
          zips: zips,
          storage: storage,
          zipPath: zipPath,
          zipName: 'trip.zip',
          node: tree.root,
          toFolder: p.dirname(zipPath),
        ),
        throwsA(isA<ZipUnreadable>()),
      );
      expect(
        Directory(p.join(p.dirname(zipPath), 'trip')).existsSync(),
        isFalse,
      );
    });
  });

  group('extracting into the vault', () {
    late Device phone;
    late TempFiles temp;
    late Directory cache;

    setUp(() async {
      phone = Device('phone', FakeSyncBackend());
      await phone.unlock();
      cache = await Directory.systemTemp.createTemp('zt-zip-cache');
      temp = TempFiles(() async => cache);
    });

    tearDown(() async {
      phone.container.dispose();
      if (await cache.exists()) await cache.delete(recursive: true);
    });

    test('files are encrypted into folders, and no plain copy stays', () async {
      final path = await write(
        'v.zip',
        zipOf({'a/b/c.txt': 'deep', 'top.txt': 'top', 'a/empty/': ''}),
      );
      final tree = await zips.open(path);
      final done = await extractToVault(
        zips: zips,
        repo: phone.repo,
        temp: temp,
        zipPath: path,
        zipName: 'v.zip',
        node: tree.root,
        parentId: null,
      );
      expect(done.name, 'v');

      final vault = await phone.repo.tree();
      final v = vault.foldersIn(null).single;
      expect(v.name, 'v');
      expect(vault.filesIn(v.id).single.name, 'top.txt');
      final a = vault.foldersIn(v.id).single;
      expect(vault.foldersIn(a.id).map((f) => f.name).toSet(), {'b', 'empty'});
      final b = vault.foldersIn(a.id).firstWhere((f) => f.name == 'b');
      final c = vault.filesIn(b.id).single;
      expect(utf8.decode(await phone.repo.readAll(c)), 'deep');

      final work = Directory(p.join(cache.path, TempFiles.workFolder));
      final left = work.existsSync()
          ? work.listSync(recursive: true).whereType<File>().toList()
          : <File>[];
      expect(left, isEmpty);
    });

    test('password-protected files are left out and counted', () async {
      final bytes = zipOf({'open.txt': 'yes', 'shut.txt': 'no'});
      // Mark the second entry as encrypted (general purpose flag bit 0).
      final data = ByteData.sublistView(bytes);
      var seen = 0;
      for (var i = 0; i + 4 <= bytes.length; i++) {
        if (data.getUint32(i, Endian.little) == 0x02014b50 && seen++ == 1) {
          data.setUint16(i + 8, 1, Endian.little);
        }
      }
      final path = await write('locked.zip', bytes);
      final tree = await zips.open(path);
      expect(tree.locked, 1);
      final done = await extractToVault(
        zips: zips,
        repo: phone.repo,
        temp: temp,
        zipPath: path,
        zipName: 'locked.zip',
        node: tree.root,
        parentId: null,
      );
      expect(done.lockedLeftOut, 1);
      final vault = await phone.repo.tree();
      final folder = vault.foldersIn(null).single;
      expect(vault.filesIn(folder.id).map((f) => f.name), ['open.txt']);
    });
  });

  group('compressing', () {
    test('a folder round-trips, links left out', () async {
      final src = Directory(p.join(dir.path, 'src'));
      await Directory(p.join(src.path, 'sub', 'empty')).create(recursive: true);
      await File(p.join(src.path, 'a.txt')).writeAsString('A');
      await File(p.join(src.path, 'sub', 'b.txt')).writeAsString('B');
      final outside = File(p.join(dir.path, 'outside.txt'))
        ..writeAsStringSync('private');
      await Link(p.join(src.path, 'link.txt')).create(outside.path);

      final target = p.join(dir.path, 'src.zip');
      await zips.create(src.path, target);
      final tree = await zips.open(target);
      final top = tree.root.child('src')!;
      expect(top.files.map((f) => f.name), ['a.txt']);
      final sub = top.child('sub')!;
      expect(sub.child('b.txt'), isNotNull);
      expect(sub.child('empty')!.isFolder, isTrue);
    });

    test('a single file', () async {
      final f = await write('note.txt', utf8.encode('hello'));
      final target = p.join(dir.path, 'note.zip');
      await zips.create(f, target);
      final tree = await zips.open(target);
      final note = tree.root.child('note.txt')!;
      expect(
        utf8.decode(await zips.read(target, note.item!, maxBytes: 10)),
        'hello',
      );
    });
  });

  test('clearing plain copies also clears the zip work folder', () async {
    final cache = await Directory.systemTemp.createTemp('zt-zip-clear');
    addTearDown(() => cache.delete(recursive: true));
    final temp = TempFiles(() async => cache);
    final f = await temp.work('vault.zip');
    await f.writeAsString('plain');
    await temp.clear();
    expect(f.existsSync(), isFalse);
    expect(
      Directory(p.join(cache.path, TempFiles.workFolder)).existsSync(),
      isFalse,
    );
  });
}
