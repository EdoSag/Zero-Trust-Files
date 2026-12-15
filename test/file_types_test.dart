import 'package:flutter_test/flutter_test.dart';
import 'package:zerotrust_files/common/file_types.dart';

void main() {
  test('the type comes from the ending, whatever its case', () {
    expect(mimeTypeOf('Scan.PDF'), 'application/pdf');
    expect(mimeTypeOf('photo.jpeg'), 'image/jpeg');
    expect(mimeTypeOf('notes.txt'), 'text/plain');
    expect(mimeTypeOf('mystery.xyz'), isNull);
    expect(mimeTypeOf('no ending'), isNull);
  });

  test('kinds', () {
    expect(fileKindOf('a.png'), FileKind.image);
    expect(fileKindOf('a.mp4'), FileKind.video);
    expect(fileKindOf('a.mp3'), FileKind.audio);
    expect(fileKindOf('a.pdf'), FileKind.pdf);
    expect(fileKindOf('a.zip'), FileKind.archive);
    expect(fileKindOf('a.docx'), FileKind.document);
    expect(fileKindOf('a.apk'), FileKind.app);
    expect(fileKindOf('a.json'), FileKind.text);
    expect(fileKindOf('a.xyz'), FileKind.other);
  });

  test('a stored type wins over the ending', () {
    expect(fileKindOf('export.bin', 'image/png'), FileKind.image);
  });

  test('what the built-in viewer shows', () {
    expect(canShowImage('a.jpg'), isTrue);
    expect(canShowImage('a.webp'), isTrue);
    // Flutter can't draw these by itself: they go to another app.
    expect(canShowImage('a.heic'), isFalse);
    expect(canShowImage('a.svg'), isFalse);
    expect(canShowText('a.md'), isTrue);
    expect(canShowText('a.pdf'), isFalse);
  });
}
