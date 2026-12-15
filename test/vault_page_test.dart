import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/ui/file_view_page.dart';
import 'package:zerotrust_files/ui/vault_page.dart';
import 'package:zerotrust_files/vault/vault_store.dart';

import 'support/files_device.dart';

Stream<List<int>> _text(String text) => Stream.value(utf8.encode(text));

void main() {
  testWidgets('an empty vault says so, and how it keeps files', (tester) async {
    final phone = await openDevice(tester);
    await showOn(tester, phone, const VaultPage());

    expect(find.text('Your vault is empty'), findsOneWidget);
    expect(find.textContaining('encrypted on this phone'), findsOneWidget);
    expect(find.byKey(const ValueKey('vaultAdd')), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('makes a folder from the Add button', (tester) async {
    final phone = await openDevice(tester);
    await showOn(tester, phone, const VaultPage());

    await tapAndWait(tester, find.byKey(const ValueKey('vaultAdd')));
    await tapAndWait(tester, find.text('New folder'));
    await tester.enterText(find.byKey(const ValueKey('nameField')), 'Trips');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    // The folder's own line; the name alone is also in the closing dialog.
    await pumpUntil(tester, find.text('Empty'));
    await pumpRounds(tester, 5);

    expect(find.text('Trips'), findsOneWidget);
    expect(find.text('Empty'), findsOneWidget);
    expect(find.text('Your vault is empty'), findsNothing);
    await finish(tester, phone);
  });

  testWidgets('a name with a slash is refused, with the reason', (
    tester,
  ) async {
    final phone = await openDevice(tester);
    await showOn(tester, phone, const VaultPage());

    await tapAndWait(tester, find.byKey(const ValueKey('vaultAdd')));
    await tapAndWait(tester, find.text('New folder'));
    await tester.enterText(find.byKey(const ValueKey('nameField')), 'a/b');
    await tapAndWait(tester, find.widgetWithText(FilledButton, 'Create'));

    expect(find.text("A name can't contain / or \\."), findsOneWidget);
    expect(find.byKey(const ValueKey('nameField')), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('adds picked files to the open folder and removes the '
      "chooser's plain copies", (tester) async {
    final chooser = FakeFileChooser([
      picked('plan.txt', utf8.encode('Lisbon in May')),
      picked('ticket.pdf', List.filled(30, 7)),
    ]);
    final phone = await openDevice(tester, chooser: chooser);
    final trips = await work(tester, () => phone.repo.createFolder('Trips'));
    await showOn(tester, phone, const VaultPage());

    await tapAndWait(tester, find.byKey(ValueKey('folder-${trips.id}')));
    expect(find.text('This folder is empty'), findsOneWidget);

    await tapAndWait(tester, find.byKey(const ValueKey('vaultAdd')));
    await tester.tap(find.text('Add files'));
    await pumpUntil(tester, find.textContaining('2 files added to the vault'));

    expect(find.textContaining('2 files added to the vault'), findsOneWidget);
    expect(find.text('plan.txt'), findsOneWidget);
    expect(find.text('ticket.pdf'), findsOneWidget);
    expect(find.textContaining('30 B'), findsOneWidget);
    expect(chooser.cleared, 1);

    final tree = phone.container.read(vaultTreeProvider).value!;
    expect(tree.filesIn(trips.id).map((f) => f.name).toSet(), {
      'plan.txt',
      'ticket.pdf',
    });

    // Up through the path at the top: the folder now counts two.
    await tapAndWait(tester, find.widgetWithText(TextButton, 'Vault'));
    expect(find.text('2 items'), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('search finds files in any folder and says where', (
    tester,
  ) async {
    final phone = await openDevice(tester);
    await work(tester, () async {
      final trips = await phone.repo.createFolder('Trips');
      await phone.repo.addFile(
        name: 'Lisbon plan.txt',
        parentId: trips.id,
        data: _text('x'),
      );
      await phone.repo.addFile(name: 'taxes.pdf', data: _text('y'));
    });
    await showOn(tester, phone, const VaultPage());
    await pumpUntil(tester, find.text('taxes.pdf'));

    await tapAndWait(tester, find.byTooltip('Search'));
    await tester.enterText(find.byKey(const ValueKey('vaultSearch')), 'lisb');
    await pumpRounds(tester, 3);

    expect(find.text('Lisbon plan.txt'), findsOneWidget);
    expect(find.text('Vault / Trips'), findsOneWidget);
    expect(find.text('taxes.pdf'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('vaultSearch')), 'zzz');
    await pumpRounds(tester, 3);
    expect(find.text('Nothing found'), findsOneWidget);
    await finish(tester, phone);
  });

  testWidgets('renames a file from its menu', (tester) async {
    final phone = await openDevice(tester);
    final file = await work(
      tester,
      () => phone.repo.addFile(name: 'draft.txt', data: _text('x')),
    );
    await showOn(tester, phone, const VaultPage());
    await pumpUntil(tester, find.text('draft.txt'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey('file-${file.id}')),
        matching: find.byTooltip('More'),
      ),
    );
    await tapAndWait(tester, find.text('Rename'));
    await tester.enterText(
      find.byKey(const ValueKey('nameField')),
      'final.txt',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    final tile = find.byKey(ValueKey('file-${file.id}'));
    await pumpUntil(
      tester,
      find.descendant(of: tile, matching: find.text('final.txt')),
    );
    await pumpRounds(tester, 5);

    expect(find.text('final.txt'), findsOneWidget);
    expect(find.text('draft.txt'), findsNothing);
    await finish(tester, phone);
  });

  testWidgets('deleting a folder asks first and says what goes with it', (
    tester,
  ) async {
    final phone = await openDevice(tester);
    final trips = await work(tester, () async {
      final folder = await phone.repo.createFolder('Trips');
      await phone.repo.addFile(
        name: 'plan.txt',
        parentId: folder.id,
        data: _text('x'),
      );
      return folder;
    });
    await showOn(tester, phone, const VaultPage());
    await pumpUntil(tester, find.text('1 item'));

    await tapAndWait(
      tester,
      find.descendant(
        of: find.byKey(ValueKey('folder-${trips.id}')),
        matching: find.byTooltip('More'),
      ),
    );
    await tapAndWait(tester, find.text('Delete'));
    expect(find.text('Delete "Trips"?'), findsOneWidget);
    expect(find.textContaining('the 1 file in it'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await pumpUntil(tester, find.text('Your vault is empty'));
    expect(find.text('Your vault is empty'), findsOneWidget);
    expect(phone.container.read(vaultTreeProvider).value!.files, isEmpty);
    await finish(tester, phone);
  });

  testWidgets('tapping a text file opens it, decrypted, in the app', (
    tester,
  ) async {
    final phone = await openDevice(tester);
    await work(
      tester,
      () => phone.repo.addFile(
        name: 'note.txt',
        data: _text('Meet at the north gate'),
      ),
    );
    await showOn(tester, phone, const VaultPage());
    await pumpUntil(tester, find.text('note.txt'));

    await tester.tap(find.text('note.txt'));
    await pumpUntil(tester, find.text('Meet at the north gate'));

    expect(find.byType(FileViewPage), findsOneWidget);
    expect(find.text('Meet at the north gate'), findsOneWidget);
    await finish(tester, phone);
  });
}
