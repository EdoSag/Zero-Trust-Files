import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/ui/files_home.dart';
import 'package:zerotrust_files/ui/settings_page.dart';

import 'support/files_device.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('zt-files-home');
    File('${root.path}/song.mp3').writeAsStringSync('x');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  testWidgets('opens on the vault; the Phone tab shows the phone', (
    tester,
  ) async {
    final access = FakePhoneAccess(storageRoot: root.path, allowed: true);
    final phone = await openDevice(tester, phone: access);
    await showOn(tester, phone, const FilesHome());

    expect(find.text('Your vault is empty'), findsOneWidget);
    expect(find.text('song.mp3').hitTestable(), findsNothing);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Phone'));
    await pumpUntil(tester, find.text('song.mp3').hitTestable());
    expect(find.text('song.mp3').hitTestable(), findsOneWidget);
    expect(find.text('Your vault is empty').hitTestable(), findsNothing);

    await tapAndWait(
      tester,
      find.widgetWithText(NavigationDestination, 'Vault'),
    );
    expect(find.text('Your vault is empty').hitTestable(), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('settings show what the vault holds and the phone access', (
    tester,
  ) async {
    final access = FakePhoneAccess(storageRoot: root.path);
    final phone = await openDevice(tester, phone: access);
    await work(
      tester,
      () => phone.repo.addFile(
        name: 'a.bin',
        data: Stream.value(List.filled(1500, 1)),
      ),
    );
    await showOn(tester, phone, const FilesSettingsPage(), tall: true);

    await pumpUntil(tester, find.text('1 file, 1.5 kB'));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('vaultSize')),
        matching: find.text('1 file, 1.5 kB'),
      ),
      findsOneWidget,
    );

    final row = find.byKey(const ValueKey('phoneAccess'));
    expect(
      find.descendant(of: row, matching: find.text('Not allowed')),
      findsOneWidget,
    );
    await tester.tap(row);
    await pumpUntil(tester, find.text('Allowed'));
    expect(
      find.descendant(of: row, matching: find.text('Allowed')),
      findsOneWidget,
    );
    await finish(tester, phone);
  });
}
