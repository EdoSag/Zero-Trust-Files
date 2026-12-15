import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/common/names.dart';

void main() {
  group('uniqueName', () {
    test('a free name stays as it is', () {
      expect(uniqueName('scan.pdf', ['notes.txt']), 'scan.pdf');
    });

    test('a taken name gets a number before its ending', () {
      expect(uniqueName('scan.pdf', ['scan.pdf']), 'scan (2).pdf');
      expect(
        uniqueName('scan.pdf', ['scan.pdf', 'scan (2).pdf']),
        'scan (3).pdf',
      );
    });

    test('names differing only in case count as the same', () {
      expect(uniqueName('Scan.PDF', ['scan.pdf']), 'Scan (2).PDF');
    });

    test('a name with no ending, or only a dot in front', () {
      expect(uniqueName('Makefile', ['Makefile']), 'Makefile (2)');
      expect(uniqueName('.nomedia', ['.nomedia']), '.nomedia (2)');
    });

    test('only the last ending moves', () {
      expect(
        uniqueName('backup.tar.gz', ['backup.tar.gz']),
        'backup.tar (2).gz',
      );
    });
  });

  group('nameProblem', () {
    test('ordinary names are fine, Hebrew too', () {
      expect(nameProblem('Taxes 2026'), isNull);
      expect(nameProblem('מסמכים'), isNull);
      expect(nameProblem('.hidden'), isNull);
    });

    test('empty, slashes, dots and very long names are refused', () {
      expect(nameProblem('   '), NameProblem.empty);
      expect(nameProblem('a/b'), NameProblem.slash);
      expect(nameProblem(r'a\b'), NameProblem.slash);
      expect(nameProblem('..'), NameProblem.dots);
      expect(nameProblem('.'), NameProblem.dots);
      expect(nameProblem('x' * 201), NameProblem.tooLong);
    });
  });
}
