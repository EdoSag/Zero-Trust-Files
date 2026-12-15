import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zerotrust_files/phone/phone_storage.dart';

void main() {
  late Directory root;
  late PhoneStorage storage;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('zt-files-phone');
    storage = PhoneStorage(root.path);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<String> file(String path, [String text = 'x']) async {
    final f = File(p.join(root.path, path));
    await f.parent.create(recursive: true);
    await f.writeAsString(text);
    return f.path;
  }

  Future<String> folder(String path) async =>
      (await Directory(p.join(root.path, path)).create(recursive: true)).path;

  Future<Set<String>> names(String path, {bool hidden = false}) async =>
      (await storage.list(path, hidden: hidden)).map((e) => e.name).toSet();

  test('lists what is in a folder, hidden files only when asked', () async {
    await file('notes.txt', 'hello');
    await file('.secret');
    await folder('Download');

    expect(await names(root.path), {'notes.txt', 'Download'});
    expect(await names(root.path, hidden: true), {
      'notes.txt',
      'Download',
      '.secret',
    });

    final entries = await storage.list(root.path);
    final notes = entries.singleWhere((e) => e.name == 'notes.txt');
    expect(notes.isFolder, isFalse);
    expect(notes.size, 5);
    expect(entries.singleWhere((e) => e.name == 'Download').isFolder, isTrue);
  });

  test('finds names at any depth, without going into hidden folders', () async {
    await file('Report.pdf');
    await file('Download/old report.txt');
    await file('Download/deep/er/REPORT final.docx');
    await file('.cache/report.tmp');
    await file('Download/photo.jpg');

    final found = await storage.search(root.path, 'report');
    expect(found.map((e) => e.name).toSet(), {
      'Report.pdf',
      'old report.txt',
      'REPORT final.docx',
    });

    final all = await storage.search(root.path, 'report', hidden: true);
    expect(all.map((e) => e.name), contains('report.tmp'));

    expect(await storage.search(root.path, '   '), isEmpty);
    expect(await storage.search(root.path, 'report', limit: 2), hasLength(2));
  });

  test('makes a folder, and refuses a name that is taken', () async {
    final made = await storage.createFolder(root.path, '  Trips ');
    expect(p.basename(made), 'Trips');
    expect(await Directory(made).exists(), isTrue);

    await expectLater(
      storage.createFolder(root.path, 'trips'),
      throwsA(isA<NameTaken>()),
    );
  });

  test('renames, also when only the capitals change', () async {
    final path = await file('Report.pdf');
    await file('other.pdf');

    final renamed = await storage.rename(path, 'report.pdf');
    expect(p.basename(renamed), 'report.pdf');
    expect(await names(root.path), {'report.pdf', 'other.pdf'});

    await expectLater(
      storage.rename(renamed, 'Other.pdf'),
      throwsA(isA<NameTaken>()),
    );
    expect(await storage.rename(renamed, 'report.pdf'), renamed);
  });

  test('deletes a file, and a folder with all that is in it', () async {
    final path = await file('a.txt');
    await file('Trips/2026/plan.txt');

    await storage.delete(path);
    await storage.delete(p.join(root.path, 'Trips'));
    expect(await names(root.path), isEmpty);
  });

  test('copies next to a file of the same name without replacing it', () async {
    final path = await file('a.txt', 'new');
    await file('Docs/a.txt', 'old');

    final copy = await storage.copy(path, p.join(root.path, 'Docs'));
    expect(p.basename(copy), 'a (2).txt');
    expect(await File(copy).readAsString(), 'new');
    expect(await File(p.join(root.path, 'Docs/a.txt')).readAsString(), 'old');
    expect(await File(path).exists(), isTrue);
  });

  test('copies a folder with everything in it', () async {
    await file('Trips/2026/plan.txt', 'plan');
    await file('Trips/list.txt', 'list');
    final docs = await folder('Docs');

    final copy = await storage.copy(p.join(root.path, 'Trips'), docs);
    expect(await File(p.join(copy, '2026/plan.txt')).readAsString(), 'plan');
    expect(await File(p.join(copy, 'list.txt')).readAsString(), 'list');
    expect(await Directory(p.join(root.path, 'Trips')).exists(), isTrue);
  });

  test('moves a file or folder, and leaves it be when already there', () async {
    final path = await file('a.txt', 'text');
    final docs = await folder('Docs');
    await file('Trips/plan.txt');

    final moved = await storage.move(path, docs);
    expect(moved, p.join(docs, 'a.txt'));
    expect(await File(path).exists(), isFalse);
    expect(await File(moved).readAsString(), 'text');
    expect(await storage.move(moved, docs), moved);

    final trips = await storage.move(p.join(root.path, 'Trips'), docs);
    expect(await File(p.join(trips, 'plan.txt')).exists(), isTrue);
  });

  test('a folder cannot go into itself or a folder inside it', () async {
    final trips = await folder('Trips');
    final inner = await folder('Trips/2026');

    await expectLater(storage.move(trips, inner), throwsA(isA<IntoItself>()));
    await expectLater(storage.copy(trips, trips), throwsA(isA<IntoItself>()));
  });

  test('nothing reaches outside the storage it shows', () async {
    final outside = p.join(root.path, '..');
    final inside = await file('a.txt');

    expect(storage.contains(outside), isFalse);
    expect(storage.contains(p.join(root.path, 'Docs/../a.txt')), isTrue);
    await expectLater(storage.list(outside), throwsA(isA<OutsideStorage>()));
    await expectLater(
      storage.createFolder(root.path, '../escaped'),
      throwsA(isA<OutsideStorage>()),
    );
    await expectLater(
      storage.rename(inside, '../../a.txt'),
      throwsA(isA<OutsideStorage>()),
    );
    await expectLater(
      storage.copy(inside, outside),
      throwsA(isA<OutsideStorage>()),
    );
    await expectLater(
      storage.delete(root.path),
      throwsA(isA<OutsideStorage>()),
    );
    await expectLater(
      storage.rename(root.path, 'x'),
      throwsA(isA<OutsideStorage>()),
    );
  });

  test('gives the folders from the top down to a path', () async {
    final inner = await folder('Trips/2026');
    expect(storage.pathTo(inner), [
      p.normalize(root.path),
      p.join(root.path, 'Trips'),
      inner,
    ]);
  });

  test('a new file never takes the place of one that is there', () async {
    await file('a.txt');
    expect(
      await storage.freePath(root.path, 'a.txt'),
      p.join(root.path, 'a (2).txt'),
    );
    expect(
      await storage.freePath(root.path, 'b.txt'),
      p.join(root.path, 'b.txt'),
    );
  });
}
