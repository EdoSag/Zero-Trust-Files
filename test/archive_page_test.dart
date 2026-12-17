import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zerotrust_files/common/temp_files.dart';
import 'package:zerotrust_files/ui/archive_page.dart';
import 'package:zerotrust_files/ui/phone_page.dart';
import 'package:zerotrust_files/ui/vault_page.dart';

import 'support/files_device.dart';

List<int> tripZip() => ZipEncoder().encodeBytes(
  Archive()
    ..add(ArchiveFile.string('day1/beach.txt', 'sand'))
    ..add(ArchiveFile.string('readme.txt', 'hello'))
    ..add(ArchiveFile.string('../../escape.txt', 'nope')),
);

void main() {
  late Directory root;
  late Directory cache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('zt-files-archive');
    cache = Directory.systemTemp.createTempSync('zt-files-archive-cache');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
    if (cache.existsSync()) cache.deleteSync(recursive: true);
  });

  testWidgets('a phone zip opens as folders and unpacks beside itself', (
    tester,
  ) async {
    final zip = File(p.join(root.path, 'Download', 'trip.zip'))
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(tripZip());
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('Download'));
    await tester.tap(find.text('Download'));
    await pumpUntil(tester, find.text('trip.zip'));

    await tester.tap(find.text('trip.zip'));
    await pumpUntil(tester, find.text('readme.txt'));
    expect(find.text('day1'), findsOneWidget);
    expect(find.textContaining("1 item isn't shown"), findsOneWidget);

    await tester.tap(find.text('day1'));
    await pumpUntil(tester, find.text('beach.txt'));
    await tester.tap(find.text('beach.txt'));
    await pumpUntil(tester, find.text('sand'));
    expect(find.text('sand'), findsOneWidget);
    await tester.tap(find.byType(BackButton).last);
    await pumpRounds(tester, 5);

    await tapAndWait(tester, find.byKey(const ValueKey('zipExtractAll')));
    await tester.tap(find.text('Extract here'));
    await pumpUntil(tester, find.text('Extracted to "trip"'));

    expect(find.text('Extracted to "trip"'), findsOneWidget);
    final out = p.join(zip.parent.path, 'trip');
    expect(File(p.join(out, 'day1', 'beach.txt')).readAsStringSync(), 'sand');
    expect(File(p.join(root.path, 'escape.txt')).existsSync(), isFalse);
    await finish(tester, phone);
  });

  testWidgets('a vault zip unpacks only into the vault, and its plain copy '
      'goes when the page closes', (tester) async {
    final phone = await openDevice(
      tester,
      overrides: [
        tempFilesProvider.overrideWithValue(TempFiles(() async => cache)),
      ],
    );
    await work(
      tester,
      () => phone.repo.addFile(name: 'trip.zip', data: Stream.value(tripZip())),
    );
    await showOn(tester, phone, const VaultPage());
    await pumpUntil(tester, find.text('trip.zip'));

    await tester.tap(find.text('trip.zip'));
    await pumpUntil(tester, find.text('readme.txt'));

    await tapAndWait(tester, find.byKey(const ValueKey('zipExtractAll')));
    expect(find.text('Extract here'), findsNothing);
    expect(find.text('Extract to phone…'), findsNothing);
    await tester.tap(find.text('Extract to vault…'));
    await pumpRounds(tester, 8);
    await tester.tap(find.byKey(const ValueKey('pickHere')));
    await pumpUntil(tester, find.text('Extracted into the vault, encrypted'));
    expect(find.text('Extracted into the vault, encrypted'), findsOneWidget);

    final tree = await work(tester, () => phone.repo.tree());
    final folder = tree.foldersIn(null).single;
    expect(folder.name, 'trip');
    expect(tree.filesIn(folder.id).single.name, 'readme.txt');

    // The progress dialog's closing fade still covers the page.
    await pumpRounds(tester, 10);
    await tester.tap(find.byType(BackButton).last);
    for (
      var i = 0;
      i < 100 && find.byType(ArchivePage).evaluate().isNotEmpty;
      i++
    ) {
      await pumpRounds(tester, 1);
    }
    expect(find.byType(ArchivePage), findsNothing);
    await pumpRounds(tester, 5);
    final work0 = Directory(p.join(cache.path, TempFiles.workFolder));
    final left = work0.existsSync()
        ? work0.listSync(recursive: true).whereType<File>().toList()
        : <File>[];
    expect(left, isEmpty);
    await finish(tester, phone);
  });
}
