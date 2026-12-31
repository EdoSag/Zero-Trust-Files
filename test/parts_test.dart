import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/vault/parts.dart';

void main() {
  Future<List<List<int>>> cut(List<List<int>> chunks, int size) async => [
    await for (final part in inParts(Stream.fromIterable(chunks), size))
      part.toList(),
  ];

  test(
    'chunks of any size come out as full parts and a shorter last',
    () async {
      expect(
        await cut([
          [1, 2, 3, 4, 5],
          [6],
          [7, 8, 9, 10, 11],
        ], 4),
        [
          [1, 2, 3, 4],
          [5, 6, 7, 8],
          [9, 10, 11],
        ],
      );
    },
  );

  test('an exact multiple has no empty last part', () async {
    expect(
      await cut([
        [1, 2, 3, 4, 5, 6],
      ], 3),
      [
        [1, 2, 3],
        [4, 5, 6],
      ],
    );
  });

  test('an empty file has no parts', () async {
    expect(await cut([], 4), isEmpty);
    expect(await cut([[]], 4), isEmpty);
  });

  test(
    'a part is its own copy, not a view of the chunk it came from',
    () async {
      final chunk = Uint8List.fromList([1, 2, 3, 4]);
      final parts = await inParts(Stream.value(chunk), 2).toList();
      chunk[0] = 99;
      expect(parts.first, [1, 2]);
    },
  );

  test('parts stay under the limit for one encrypted file', () {
    expect(vaultPartBytes, lessThan(20 * 1000 * 1000));
  });
}
