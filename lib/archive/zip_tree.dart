import '../common/names.dart';
import 'zip_reader.dart';

/// The safe path of a zip entry: its folder names and its own name, or null
/// when the entry must not be unpacked at all. A zip can name an entry
/// anything, including "../../.bashrc" or "/data/…" ("zip slip"), so names
/// are never used as paths as they come: a name that climbs out (".."),
/// starts at the top ("/", "C:"), or holds a part no phone could store
/// (too long) is refused. Backslashes count as folder separators, as Windows writes them.
List<String>? zipPathSegments(String raw) {
  final name = raw.replaceAll('\\', '/');
  if (name.startsWith('/')) return null;
  if (RegExp(r'^[A-Za-z]:').hasMatch(name)) return null;
  final out = <String>[];
  for (final raw in name.split('/')) {
    if (raw.isEmpty || raw == '.') continue;
    if (raw == '..') return null;
    // Characters Android's shared storage refuses, and control characters,
    // become "_"; spaces around a name are dropped.
    final part = raw.replaceAll(_badChars, '_').trim();
    if (part == '..' || nameProblem(part) != null) return null;
    if (part == '.') continue;
    out.add(part);
  }
  return out.isEmpty ? null : out;
}

final _badChars = RegExp(r'[\x00-\x1f:*?"<>|]');

/// A folder or file inside a zip, under the name it is shown and unpacked
/// as. Two entries the phone would see as the same name (a zip may list
/// "a.txt" twice, or "A.txt" beside "a.txt") get " (2)", so unpacking
/// never overwrites one with the other.
class ZipNode {
  ZipNode._folder(this.name, this.parent) : item = null;
  ZipNode._file(this.name, this.parent, ZipItem this.item);

  final String name;
  final ZipNode? parent;

  /// The entry for a file. Null for a folder.
  final ZipItem? item;

  /// A folder's own entry, when the zip lists one (for its date).
  ZipItem? folderItem;

  final _children = <String, ZipNode>{};

  /// Folder names as the zip spells them (lower case), to the folder they
  /// became: a later "a/b.txt" finds the same "a", even if it had to be
  /// renamed.
  final _folderNames = <String, ZipNode>{};
  final _nextNumber = <String, int>{};

  bool get isFolder => item == null;

  Iterable<ZipNode> get children => _children.values;

  List<ZipNode> get folders => [
    for (final c in _children.values)
      if (c.isFolder) c,
  ];

  List<ZipNode> get files => [
    for (final c in _children.values)
      if (!c.isFolder) c,
  ];

  DateTime? get modified => (item ?? folderItem)?.modified;

  /// A file's unpacked size; for a folder, everything inside it.
  int get size => item?.size ?? children.fold(0, (sum, c) => sum + c.size);

  /// The names from the top of the zip down to this one. Empty at the top.
  List<String> get path {
    final out = <String>[];
    var at = this;
    while (at.parent != null) {
      out.add(at.name);
      at = at.parent!;
    }
    return out.reversed.toList();
  }

  ZipNode? child(String name) => _children[name.toLowerCase()];

  ZipNode _folder(String name) {
    final key = name.toLowerCase();
    final known = _folderNames[key];
    if (known != null) return known;
    final unique = _unique(name);
    final folder = ZipNode._folder(unique, this);
    _children[unique.toLowerCase()] = folder;
    _folderNames[key] = folder;
    return folder;
  }

  /// [name], or the next free "name (n)" when a sibling has it, as
  /// [uniqueName] picks, without rebuilding the sibling names each time,
  /// since a zip may hold many thousands of files in one folder.
  String _unique(String name) {
    final key = name.toLowerCase();
    if (!_children.containsKey(key)) return name;
    var n = _nextNumber[key] ?? 2;
    while (_children.containsKey(numberedName(name, n).toLowerCase())) {
      n++;
    }
    _nextNumber[key] = n + 1;
    return numberedName(name, n);
  }

  void _file(String name, ZipItem item) {
    final unique = _unique(name);
    _children[unique.toLowerCase()] = ZipNode._file(unique, this, item);
  }

  /// Every file under this node (the node itself, for a file), with its
  /// path from here; and every folder, so empty ones are kept too.
  ({List<(List<String>, ZipNode)> files, List<List<String>> folders})
  contents() {
    final files = <(List<String>, ZipNode)>[];
    final folders = <List<String>>[];
    void walk(ZipNode node, List<String> at) {
      for (final c in node.children) {
        final path = [...at, c.name];
        if (c.isFolder) {
          folders.add(path);
          walk(c, path);
        } else {
          files.add((path, c));
        }
      }
    }

    if (isFolder) {
      walk(this, const []);
    } else {
      files.add((const [], this));
    }
    return (files: files, folders: folders);
  }
}

/// What a zip holds, as folders and files.
class ZipTree {
  ZipTree._(this.root, {required this.leftOut, required this.locked});

  /// Builds the tree from the zip's entries. Entries with unsafe names and
  /// links are left out and counted in [leftOut].
  factory ZipTree.of(List<ZipItem> items) {
    final root = ZipNode._folder('', null);
    var leftOut = 0;
    var locked = 0;
    for (final item in items) {
      final segments = zipPathSegments(item.rawName);
      if (segments == null || item.link) {
        leftOut++;
        continue;
      }
      var at = root;
      final folders = item.isFolder
          ? segments
          : segments.sublist(0, segments.length - 1);
      for (final name in folders) {
        at = at._folder(name);
      }
      if (item.isFolder) {
        at.folderItem ??= item;
      } else {
        if (item.locked) locked++;
        at._file(segments.last, item);
      }
    }
    return ZipTree._(root, leftOut: leftOut, locked: locked);
  }

  final ZipNode root;

  /// Entries not shown and never unpacked: names that point outside the
  /// zip, and links.
  final int leftOut;

  /// Files protected with a password inside the zip.
  final int locked;

  /// The folder at [path], or null when it is not there.
  ZipNode? folderAt(List<String> path) {
    var at = root;
    for (final name in path) {
      final next = at.child(name);
      if (next == null || !next.isFolder) return null;
      at = next;
    }
    return at;
  }
}
