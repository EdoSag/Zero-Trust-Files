import 'package:path/path.dart' as p;

/// [wanted], or "name (2).ext", "name (3).ext"… when [taken] already has
/// it, so adding a second "scan.pdf" keeps both. Names are compared without
/// regard to case, the way phone storage treats them.
String uniqueName(String wanted, Iterable<String> taken) {
  final used = {for (final t in taken) t.toLowerCase()};
  if (!used.contains(wanted.toLowerCase())) return wanted;
  final ext = _extension(wanted);
  final base = wanted.substring(0, wanted.length - ext.length);
  for (var n = 2; ; n++) {
    final candidate = '$base ($n)$ext';
    if (!used.contains(candidate.toLowerCase())) return candidate;
  }
}

/// ".pdf" of "scan.pdf"; nothing for ".nomedia" or "Makefile".
String _extension(String name) {
  final ext = p.extension(name);
  return ext == name ? '' : ext;
}

/// Why [name] can't be a file or folder name, or null when it can.
enum NameProblem { empty, slash, dots, tooLong }

NameProblem? nameProblem(String name) {
  final n = name.trim();
  if (n.isEmpty) return NameProblem.empty;
  if (n.contains('/') || n.contains('\\') || n.contains('\u0000')) {
    return NameProblem.slash;
  }
  if (n == '.' || n == '..') return NameProblem.dots;
  // Phone storage refuses names over 255 bytes; UTF-16 units are a close,
  // stricter-for-Latin stand-in that needs no encoding here.
  if (n.length > 200) return NameProblem.tooLong;
  return null;
}
