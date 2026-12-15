import 'dart:math';
import 'dart:typed_data';

/// The most one encrypted part of a vault file holds. Under the core's
/// 20 MB limit for one encrypted file, so a part never fails for size, and
/// small enough that adding or reading a large file never holds more than
/// about two parts in memory.
const vaultPartBytes = 16 * 1000 * 1000;

/// [data] cut into parts of exactly [partBytes], the last one shorter.
/// Nothing at all for an empty stream.
Stream<Uint8List> inParts(Stream<List<int>> data, int partBytes) async* {
  if (partBytes <= 0) throw ArgumentError.value(partBytes, 'partBytes');
  final part = BytesBuilder(copy: true);
  await for (final chunk in data) {
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    var offset = 0;
    while (offset < bytes.length) {
      final take = min(partBytes - part.length, bytes.length - offset);
      part.add(Uint8List.sublistView(bytes, offset, offset + take));
      offset += take;
      if (part.length == partBytes) yield part.takeBytes();
    }
  }
  if (part.length > 0) yield part.takeBytes();
}
