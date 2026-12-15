import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zerotrust_files/ui/phone_page.dart';

import 'support/files_device.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('zt-files-phone-page');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  String file(String path, [String text = 'x']) {
    final f = File(p.join(root.path, path))..parent.createSync(recursive: true);
    f.writeAsStringSync(text);
    return f.path;
  }

  testWidgets('asks for access first, then shows the phone\'s folders', (
    tester,
  ) async {
    file('Download/invoice.pdf');
    file('notes.txt', 'hello');
    final access = FakePhoneAccess(storageRoot: root.path);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());

    expect(find.text("Browse your phone's files"), findsOneWidget);
    expect(find.textContaining('nothing here is uploaded'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('allowAccess')));
    await pumpUntil(tester, find.text('notes.txt'));

    expect(find.text('Download'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
    expect(find.textContaining('5 B'), findsOneWidget);
    // Folders come before files.
    expect(
      tester.getTopLeft(find.text('Download')).dy,
      lessThan(tester.getTopLeft(find.text('notes.txt')).dy),
    );
    await finish(tester, phone);
  });

  testWidgets('keeps asking while access is not given', (tester) async {
    final access = FakePhoneAccess(storageRoot: root.path)..onRequest = (_) {};
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());

    await tapAndWait(tester, find.byKey(const ValueKey('allowAccess')));
    expect(find.byKey(const ValueKey('allowAccess')), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('says so on a device with no shared storage', (tester) async {
    final phone = await openDevice(tester, phone: FakePhoneAccess());
    await showOn(tester, phone, const PhonePage());

    expect(
      find.text("Phone storage isn't available on this device."),
      findsOneWidget,
    );
    await finish(tester, phone);
  });

  testWidgets('opens a folder, shows the way back and makes a folder there', (
    tester,
  ) async {
    file('Download/invoice.pdf');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('Download'));

    await tester.tap(find.text('Download'));
    await pumpUntil(tester, find.text('invoice.pdf'));
    expect(find.widgetWithText(TextButton, 'Phone'), findsOneWidget);

    await tapAndWait(tester, find.byKey(const ValueKey('phoneNewFolder')));
    await tester.enterText(find.byKey(const ValueKey('nameField')), '2026');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await pumpUntil(
      tester,
      find.byKey(ValueKey(p.join(root.path, 'Download', '2026'))),
    );

    expect(
      Directory(p.join(root.path, 'Download', '2026')).existsSync(),
      isTrue,
    );

    await tester.tap(find.widgetWithText(TextButton, 'Phone'));
    await pumpUntil(
      tester,
      find.byKey(ValueKey(p.join(root.path, 'Download'))),
    );
    expect(find.text('invoice.pdf'), findsNothing);
    await finish(tester, phone);
  });

  testWidgets('hidden files show only when asked for', (tester) async {
    file('.nomedia');
    file('photo.jpg');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('photo.jpg'));
    expect(find.text('.nomedia'), findsNothing);

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('More'),
      ),
    );
    await tester.tap(find.byType(CheckedPopupMenuItem<void>));
    await pumpUntil(tester, find.text('.nomedia'));
    expect(find.text('.nomedia'), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('search looks through the folders below', (tester) async {
    file('Download/2026/Invoice March.pdf');
    file('notes.txt');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('notes.txt'));

    await tapAndWait(tester, find.byTooltip('Search'));
    await tester.enterText(find.byKey(const ValueKey('phoneSearch')), 'invo');
    // Searching waits for a pause in typing.
    await tester.pump(const Duration(milliseconds: 400));
    await pumpUntil(tester, find.text('Invoice March.pdf'));

    expect(find.text('Invoice March.pdf'), findsOneWidget);
    expect(find.text('Phone / Download / 2026'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);
    await finish(tester, phone);
  });

  testWidgets('moving a file to the vault encrypts it, then removes it from '
      'the phone', (tester) async {
    final path = file('passport.txt', 'P1234567');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('passport.txt'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(path)),
        matching: find.byTooltip('More'),
      ),
    );
    await tapAndWait(tester, find.text('Move to vault'));
    await tester.tap(find.byKey(const ValueKey('pickHere')));
    await pumpUntil(tester, find.text('Moved to the vault'));

    expect(find.text('Moved to the vault'), findsOneWidget);
    expect(File(path).existsSync(), isFalse);
    final tree = await work(tester, () => phone.repo.tree());
    final stored = tree.files.single;
    expect(stored.name, 'passport.txt');
    final bytes = await work(tester, () => phone.repo.readAll(stored));
    expect(String.fromCharCodes(bytes), 'P1234567');

    await pumpUntil(tester, find.text('This folder is empty'));
    expect(find.text('passport.txt'), findsNothing);
    await finish(tester, phone);
  });

  testWidgets('copying to the vault leaves the file on the phone', (
    tester,
  ) async {
    final path = file('list.txt', 'milk');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('list.txt'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(path)),
        matching: find.byTooltip('More'),
      ),
    );
    await tapAndWait(tester, find.text('Copy to vault'));
    await tester.tap(find.byKey(const ValueKey('pickHere')));
    await pumpUntil(tester, find.text('Copied to the vault'));

    expect(File(path).existsSync(), isTrue);
    final tree = await work(tester, () => phone.repo.tree());
    expect(tree.files.single.name, 'list.txt');
    await finish(tester, phone);
  });

  testWidgets('deleting from the phone asks first', (tester) async {
    final path = file('old.txt');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('old.txt'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(path)),
        matching: find.byTooltip('More'),
      ),
    );
    await tapAndWait(tester, find.text('Delete'));
    expect(find.text('Delete "old.txt"?'), findsOneWidget);
    expect(File(path).existsSync(), isTrue);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpUntil(tester, find.text('This folder is empty'));
    expect(File(path).existsSync(), isFalse);
    await finish(tester, phone);
  });

  testWidgets('"Open in another app" hands the file to Android, and says '
      'when nothing opens it', (tester) async {
    final path = file('model.xyz');
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true)
      ..canOpen = false;
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const PhonePage());
    await pumpUntil(tester, find.text('model.xyz'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey(path)),
        matching: find.byTooltip('More'),
      ),
    );
    await tester.tap(find.text('Open in another app'));
    await pumpUntil(
      tester,
      find.text('No app on this phone opens this kind of file.'),
    );

    expect(access.opened, [path]);
    expect(
      find.text('No app on this phone opens this kind of file.'),
      findsOneWidget,
    );
    await finish(tester, phone);
  });
}
