import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_files/ui/files_home.dart';

import 'support/files_device.dart';

void main() {
  test('every English string has a Hebrew translation with the same '
      'placeholders', () {
    Map<String, dynamic> read(String lang) =>
        jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
            as Map<String, dynamic>;
    final en = read('en');
    final he = read('he');
    for (final key in en.keys.where((k) => !k.startsWith('@'))) {
      expect(he[key], isA<String>(), reason: 'app_he.arb is missing "$key"');
      final meta = en['@$key'] as Map<String, dynamic>?;
      final placeholders = meta?['placeholders'] as Map<String, dynamic>?;
      for (final name in placeholders?.keys ?? const <String>[]) {
        expect(
          RegExp('\\{$name[,}]').hasMatch(en[key] as String),
          isTrue,
          reason: '"$key" lists {$name} but the English text lacks it',
        );
        expect(
          RegExp('\\{$name[,}]').hasMatch(he[key] as String),
          isTrue,
          reason: 'the Hebrew "$key" lacks {$name}',
        );
      }
    }
    for (final key in he.keys.where((k) => !k.startsWith('@'))) {
      expect(en[key], isA<String>(), reason: 'app_en.arb is missing "$key"');
    }
  });

  testWidgets('Hebrew: translated and right-to-left', (tester) async {
    final phone = await openDevice(tester);
    final trips = await work(tester, () => phone.repo.createFolder('טיולים'));
    await showOn(tester, phone, const FilesHome(), locale: ZtLanguages.hebrew);
    final tile = find.byKey(ValueKey('folder-${trips.id}'));
    await pumpUntil(tester, tile);

    expect(
      Directionality.of(tester.element(find.byType(FilesHome))),
      TextDirection.rtl,
    );
    expect(find.text('כספת'), findsWidgets); // "Vault": title and tab.
    expect(find.text('ריקה'), findsOneWidget); // The folder is "Empty".

    final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    // The folder's name starts from the right, its menu sits on the left.
    expect(
      tester.getCenter(find.text('טיולים')).dx,
      greaterThan(
        tester
            .getCenter(
              find.descendant(of: tile, matching: find.byType(IconButton)),
            )
            .dx,
      ),
    );
    // The Add button moves to the left corner.
    expect(
      tester.getCenter(find.byKey(const ValueKey('vaultAdd'))).dx,
      lessThan(width / 2),
    );
    await finish(tester, phone);
  });
}
