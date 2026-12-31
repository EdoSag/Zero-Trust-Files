import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';

/// One entry of a zip, as its central directory lists it. [index] is its
/// place in that list, which is how it is read again later.
class ZipItem {
  const ZipItem({
    required this.index,
    required this.rawName,
    required this.isFolder,
    required this.size,
    required this.compressedSize,
    required this.modified,
    this.locked = false,
    this.link = false,
  });

  final int index;

  /// The name exactly as the zip has it. Never used as a path: see
  /// `zipPathSegments`.
  final String rawName;
  final bool isFolder;

  /// The size the zip says the entry has once unpacked.
  final int size;
  final int compressedSize;
  final DateTime? modified;

  /// Encrypted with a password inside the zip. Not opened in this version.
  final bool locked;

  /// A symbolic link. Never written anywhere.
  final bool link;
}

/// Not a zip, or a zip too damaged to read.
class ZipUnreadable implements Exception {
  const ZipUnreadable();
}

/// More entries, or more unpacked bytes, than this app will take on at
/// once, or an entry packed so tightly that it looks built to fill the
/// phone (a "zip bomb").
class ZipTooLarge implements Exception {
  const ZipTooLarge();
}

/// An entry protected with a password inside the zip.
class ZipItemLocked implements Exception {
  const ZipItemLocked();
}

/// The most entries a zip may list.
const maxZipItems = 100000;

/// The most bytes one extraction may unpack, counted from the sizes the zip
/// declares (the reader never unpacks past those).
const maxExtractBytes = 4 * 1024 * 1024 * 1024;

/// Entries larger than [ratioFloorBytes] may unpack to at most [maxRatio]
/// times their packed size. Ordinary files stay far below; zip bombs are
/// far above.
const maxRatio = 200;
const ratioFloorBytes = 16 * 1024 * 1024;

/// Reads the list of entries of the zip at [path]. Synchronous: run it in
/// an isolate (see `ZipFiles`).
List<ZipItem> readZipItems(String path) {
  final input = InputFileStream(path);
  try {
    final dir = ZipDirectory();
    final items = <ZipItem>[];
    try {
      // One header at a time, so a zip that lists millions of entries is
      // refused before they are all in memory.
      for (final h in dir.headers(input, verify: true, files: false)) {
        if (items.length >= maxZipItems) throw const ZipTooLarge();
        items.add(_item(items.length, h));
      }
    } on ArchiveException {
      throw const ZipUnreadable();
    } on RangeError {
      throw const ZipUnreadable();
    } on FormatException {
      throw const ZipUnreadable();
    }
    if (dir.filePosition < 0) throw const ZipUnreadable();
    return items;
  } finally {
    input.closeSync();
  }
}

ZipItem _item(int index, ZipFileHeader h) {
  final name = h.filename;
  final madeBy = h.versionMadeBy >> 8;
  final mode = h.externalFileAttributes >> 16;
  final unix = madeBy == 3;
  final isFolder =
      name.endsWith('/') ||
      name.endsWith('\\') ||
      (madeBy == 0 && h.externalFileAttributes & 0x10 != 0) ||
      (unix && mode & 0xf000 == 0x4000);
  return ZipItem(
    index: index,
    rawName: name,
    isFolder: isFolder,
    size: h.uncompressedSize,
    compressedSize: h.compressedSize,
    modified: _dosDate(h.lastModifiedFileDate, h.lastModifiedFileTime),
    // Bit 0: encrypted (ZipCrypto); method 99: AES.
    locked: h.generalPurposeBitFlag & 0x1 != 0 || h.compressionMethod == 99,
    link: unix && mode & 0xf000 == 0xa000,
  );
}

DateTime? _dosDate(int date, int time) {
  if (date == 0) return null;
  final year = 1980 + (date >> 9);
  final month = (date >> 5) & 0xf;
  final day = date & 0x1f;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return DateTime(
    year,
    month,
    day,
    time >> 11,
    (time >> 5) & 0x3f,
    (time & 0x1f) * 2,
  );
}

/// Throws [ZipTooLarge] when unpacking [items] together would pass this
/// app's limits.
void checkExtraction(Iterable<ZipItem> items) {
  var total = 0;
  for (final item in items) {
    if (item.isFolder || item.link) continue;
    if (item.size < 0) throw const ZipTooLarge();
    total += item.size;
    if (total > maxExtractBytes) throw const ZipTooLarge();
    if (item.size > ratioFloorBytes &&
        item.size > item.compressedSize * maxRatio) {
      throw const ZipTooLarge();
    }
  }
}

/// The whole of entry [index], unpacked, at most [maxBytes]. For the
/// viewer: only small entries are read this way.
Uint8List readZipItem(String path, int index, {required int maxBytes}) =>
    _withDirectory(path, (dir) {
      final header = _header(dir, index);
      if (header.uncompressedSize > maxBytes) throw const ZipTooLarge();
      final out = OutputMemoryStream();
      _decompress(header, out);
      return out.getBytes();
    });

/// Unpacks the entries of [plan] (entry index, file to write) from the zip
/// at [path]. Each file is written only up to the size the zip declares
/// for it; a file that fails is removed again and the error passed on.
/// [progress] hears the bytes written so far, now and then.
void extractZipItems(
  String path,
  List<(int, String)> plan, {
  SendPort? progress,
}) => _withDirectory(path, (dir) {
  var done = 0;
  for (final (index, target) in plan) {
    final header = _header(dir, index);
    final out = OutputFileStream(target);
    try {
      _decompress(header, out);
      out.closeSync();
    } on Object {
      out.closeSync();
      final f = File(target);
      if (f.existsSync()) f.deleteSync();
      rethrow;
    }
    done += header.uncompressedSize;
    progress?.send(done);
  }
});

ZipFileHeader _header(ZipDirectory dir, int index) {
  if (index < 0 || index >= dir.fileHeaders.length) {
    throw const ZipUnreadable();
  }
  final header = dir.fileHeaders[index];
  final item = _item(index, header);
  if (item.locked) throw const ZipItemLocked();
  if (item.isFolder || item.link) throw const ZipUnreadable();
  return header;
}

void _decompress(ZipFileHeader header, OutputStream out) {
  final file = header.file;
  if (file == null) throw const ZipUnreadable();
  file.throwOnError = true;
  try {
    // The archive package stops at the declared size (ArchiveLimitException)
    // and checks it, so an entry can never unpack to more than it claims.
    file.decompress(out);
  } on ArchiveException {
    throw const ZipUnreadable();
  } on RangeError {
    throw const ZipUnreadable();
  } on FormatException {
    throw const ZipUnreadable();
  }
}

T _withDirectory<T>(String path, T Function(ZipDirectory) run) {
  final input = InputFileStream(path);
  try {
    final dir = ZipDirectory();
    try {
      dir.read(input, verify: true);
    } on ArchiveException {
      throw const ZipUnreadable();
    } on RangeError {
      throw const ZipUnreadable();
    } on FormatException {
      throw const ZipUnreadable();
    }
    if (dir.filePosition < 0) throw const ZipUnreadable();
    if (dir.fileHeaders.length > maxZipItems) throw const ZipTooLarge();
    return run(dir);
  } finally {
    input.closeSync();
  }
}

/// Packs the file or folder at [source] into a new zip at [target]. Links
/// are left out, so nothing outside [source] ends up in the zip. A zip
/// that fails halfway is removed again.
void createZip(String source, String target) {
  final encoder = ZipFileEncoder()..create(target);
  try {
    final type = FileSystemEntity.typeSync(source, followLinks: false);
    final name = source.split(Platform.pathSeparator).last;
    if (type == FileSystemEntityType.file) {
      encoder.addFileSync(File(source), name);
    } else if (type == FileSystemEntityType.directory) {
      _addFolder(encoder, Directory(source), name);
    } else {
      throw FileSystemException('Not a file or folder', source);
    }
    encoder.closeSync();
  } on Object {
    try {
      encoder.closeSync();
    } on Object {
      // Already broken: removed below.
    }
    final f = File(target);
    if (f.existsSync()) f.deleteSync();
    rethrow;
  }
}

void _addFolder(ZipFileEncoder encoder, Directory dir, String name) {
  final entries = dir.listSync(followLinks: false);
  if (entries.isEmpty) {
    encoder.addArchiveFile(ArchiveFile.directory('$name/'));
    return;
  }
  for (final e in entries) {
    final child = '$name/${e.path.split(Platform.pathSeparator).last}';
    final type = FileSystemEntity.typeSync(e.path, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      _addFolder(encoder, Directory(e.path), child);
    } else if (type == FileSystemEntityType.file) {
      encoder.addFileSync(File(e.path), child);
    }
  }
}
