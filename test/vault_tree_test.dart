import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/vault/vault_models.dart';
import 'package:zerotrust_files/vault/vault_tree.dart';

VaultFolder folder(String id, {String? parent, String? name}) => VaultFolder(
  id: id,
  name: name ?? id,
  parentId: parent,
  createdAt: DateTime(2026),
);

VaultFile file(String id, {String? parent, String? name, int size = 1}) =>
    VaultFile(
      id: id,
      name: name ?? id,
      parentId: parent,
      size: size,
      mimeType: null,
      parts: const [],
      addedAt: DateTime(2026),
      modifiedAt: null,
    );

void main() {
  test('folders and files show where they were put', () {
    final tree = VaultTree(
      [folder('docs'), folder('taxes', parent: 'docs')],
      [
        file('a.txt'),
        file('b.pdf', parent: 'docs'),
        file('c.pdf', parent: 'taxes'),
      ],
    );

    expect(tree.foldersIn(null).map((f) => f.id), ['docs']);
    expect(tree.foldersIn('docs').map((f) => f.id), ['taxes']);
    expect(tree.filesIn(null).map((f) => f.id), ['a.txt']);
    expect(tree.filesIn('docs').map((f) => f.id), ['b.pdf']);
    expect(tree.pathTo('taxes').map((f) => f.id), ['docs', 'taxes']);
    expect(tree.pathTo(null), isEmpty);
    expect(tree.namesIn('docs'), {'taxes', 'b.pdf'});
  });

  test('a folder or file whose parent is gone shows at the top', () {
    // The parent was deleted on another device before this one synced.
    final tree = VaultTree(
      [folder('orphan', parent: 'gone')],
      [file('lost.txt', parent: 'gone')],
    );

    expect(tree.foldersIn(null).map((f) => f.id), ['orphan']);
    expect(tree.filesIn(null).map((f) => f.id), ['lost.txt']);
    expect(tree.parentOf('orphan'), isNull);
  });

  test(
    'folders moved into each other are cut loose, the same way everywhere',
    () {
      // A into B on one phone, B into A on another.
      final a = folder('a', parent: 'b');
      final b = folder('b', parent: 'a');
      final inside = file('x.txt', parent: 'b');

      for (final folders in [
        [a, b],
        [b, a],
      ]) {
        final tree = VaultTree(folders, [inside]);
        expect(tree.foldersIn(null).map((f) => f.id), ['a']);
        expect(tree.foldersIn('a').map((f) => f.id), ['b']);
        expect(tree.pathTo('b').map((f) => f.id), ['a', 'b']);
        expect(tree.filesIn('b').single.id, 'x.txt');
      }
    },
  );

  test('a folder that is its own parent shows at the top', () {
    final tree = VaultTree([folder('self', parent: 'self')], const []);
    expect(tree.foldersIn(null).single.id, 'self');
  });

  test('a longer loop leaves every folder reachable', () {
    final tree = VaultTree([
      folder('a', parent: 'c'),
      folder('b', parent: 'a'),
      folder('c', parent: 'b'),
      folder('d', parent: 'c'),
    ], const []);

    final reachable = <String>{};
    void walk(String? at) {
      for (final f in tree.foldersIn(at)) {
        if (reachable.add(f.id)) walk(f.id);
      }
    }

    walk(null);
    expect(reachable, {'a', 'b', 'c', 'd'});
  });

  test('isInside: a folder, and anything under it', () {
    final tree = VaultTree([
      folder('a'),
      folder('b', parent: 'a'),
      folder('c', parent: 'b'),
      folder('other'),
    ], const []);

    expect(tree.isInside('a', 'a'), isTrue);
    expect(tree.isInside('c', 'a'), isTrue);
    expect(tree.isInside('other', 'a'), isFalse);
    expect(tree.isInside(null, 'a'), isFalse);
  });

  test('contentsOf: everything under a folder, at any depth', () {
    final tree = VaultTree(
      [
        folder('a'),
        folder('b', parent: 'a'),
        folder('c', parent: 'b'),
        folder('z'),
      ],
      [
        file('1', parent: 'a'),
        file('2', parent: 'c'),
        file('3', parent: 'z'),
        file('4'),
      ],
    );

    final inside = tree.contentsOf('a');
    expect(inside.folders.map((f) => f.id).toSet(), {'b', 'c'});
    expect(inside.files.map((f) => f.id).toSet(), {'1', '2'});
  });

  test('search finds names anywhere, whatever their case', () {
    final tree = VaultTree(
      [folder('f1', name: 'Tax returns'), folder('f2', name: 'Photos')],
      [
        file('1', name: 'TAXES 2025.pdf', parent: 'f2'),
        file('2', name: 'cat.jpg'),
      ],
    );

    final found = tree.search(' tax ');
    expect(found.folders.single.name, 'Tax returns');
    expect(found.files.single.name, 'TAXES 2025.pdf');
    expect(tree.search('   ').files, isEmpty);
  });

  test('totalSize adds every file', () {
    final tree = VaultTree(const [], [
      file('1', size: 10),
      file('2', size: 32, parent: 'gone'),
    ]);
    expect(tree.totalSize, 42);
  });

  test('a file keeps every field through its stored form', () {
    final original = VaultFile(
      id: 'id',
      name: 'scan.pdf',
      parentId: 'docs',
      size: 1234,
      mimeType: 'application/pdf',
      parts: const [],
      addedAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(1600000000000),
    );
    final back = VaultFile.fromJson('id', original.toJson());

    expect(back.name, 'scan.pdf');
    expect(back.parentId, 'docs');
    expect(back.size, 1234);
    expect(back.mimeType, 'application/pdf');
    expect(back.addedAt, original.addedAt);
    expect(back.modifiedAt, original.modifiedAt);
    expect(back.date, original.modifiedAt);

    // Moved to the top: the stored form says so, it doesn't leave the old
    // parent in place.
    final moved = original.copyWith(parentId: () => null);
    expect(moved.toJson().containsKey('parent'), isTrue);
    expect(VaultFile.fromJson('id', moved.toJson()).parentId, isNull);
  });

  test('a stored item from a newer or broken version still reads', () {
    final f = VaultFile.fromJson('id', const {'name': 5, 'parts': 'nope'});
    expect(f.name, '');
    expect(f.parts, isEmpty);
    expect(f.size, 0);
    final d = VaultFolder.fromJson('id', const {'parent': 7});
    expect(d.name, '');
    expect(d.parentId, isNull);

    // One unreadable part: no parts at all, never the others joined up.
    final damaged = VaultFile.fromJson('id', const {
      'name': 'a.bin',
      'size': 10,
      'parts': [
        {'nonsense': true},
      ],
    });
    expect(damaged.parts, isEmpty);
    expect(damaged.size, 10);
  });
}
