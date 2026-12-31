import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/common/sorting.dart';

void main() {
  Sortable row(String name, {int day = 1, int size = 0}) =>
      (name: name, date: DateTime(2026, 1, day), size: size);

  List<String> names(SortBy by, List<Sortable> rows) => [
    for (final r in sorted(rows, by, (r) => r)) r.name,
  ];

  test('by name: case ignored, numbers in their number order', () {
    expect(
      names(SortBy.name, [
        row('file10.txt'),
        row('File2.txt'),
        row('apple'),
        row('file1.txt'),
        row('Banana'),
      ]),
      ['apple', 'Banana', 'file1.txt', 'File2.txt', 'file10.txt'],
    );
  });

  test('leading zeros do not change the order of numbers', () {
    expect(compareNames('img007', 'img8'), lessThan(0));
    expect(compareNames('img010', 'img9'), greaterThan(0));
  });

  test('newest first, same day by name', () {
    expect(
      names(SortBy.newest, [
        row('old', day: 1),
        row('b', day: 9),
        row('a', day: 9),
        row('mid', day: 5),
      ]),
      ['a', 'b', 'mid', 'old'],
    );
  });

  test('largest first, same size by name', () {
    expect(
      names(SortBy.largest, [
        row('small', size: 1),
        row('z', size: 50),
        row('big', size: 900),
        row('y', size: 50),
      ]),
      ['big', 'y', 'z', 'small'],
    );
  });

  test('two names that differ only in case keep a steady order', () {
    expect(compareNames('a', 'A'), isNot(0));
    expect(compareNames('a', 'A'), -compareNames('A', 'a'));
  });
}
