import 'vault_models.dart';

/// The vault's folders and files as a tree.
///
/// Two devices can change the tree at the same time, so it is read
/// forgivingly: a folder or file whose parent no longer exists shows at the
/// top, and folders moved into each other (A into B on one phone, B into A
/// on another) are cut loose at one of them, so nothing is ever unreachable.
class VaultTree {
  VaultTree(Iterable<VaultFolder> folders, Iterable<VaultFile> files)
    : _folders = {for (final f in folders) f.id: f},
      files = List.unmodifiable(files) {
    for (final f in _folders.values) {
      _parent[f.id] = _folders.containsKey(f.parentId) ? f.parentId : null;
    }
    _breakLoops();
  }

  static final empty = VaultTree(const [], const []);

  final Map<String, VaultFolder> _folders;
  final List<VaultFile> files;

  /// Each folder's parent as shown (null: the top).
  final Map<String, String?> _parent = {};

  void _breakLoops() {
    final safe = <String>{};
    for (final start in _folders.keys.toList()..sort()) {
      final path = <String>[];
      String? at = start;
      while (at != null && !safe.contains(at)) {
        final seen = path.indexOf(at);
        if (seen >= 0) {
          // The loop is path[seen..]. Its lowest id moves to the top; the
          // same one on every device, so they all show the same tree.
          final loop = path.sublist(seen)..sort();
          _parent[loop.first] = null;
          break;
        }
        path.add(at);
        at = _parent[at];
      }
      safe.addAll(path);
    }
  }

  Iterable<VaultFolder> get folders => _folders.values;

  VaultFolder? folder(String? id) => id == null ? null : _folders[id];

  /// Where [folderId] shows: its parent's id, or null at the top.
  String? parentOf(String folderId) => _parent[folderId];

  String? _fileParent(VaultFile f) =>
      _folders.containsKey(f.parentId) ? f.parentId : null;

  /// The folders directly inside [folderId] (null: the top).
  List<VaultFolder> foldersIn(String? folderId) => [
    for (final f in _folders.values)
      if (_parent[f.id] == folderId) f,
  ];

  /// The files directly inside [folderId] (null: the top).
  List<VaultFile> filesIn(String? folderId) => [
    for (final f in files)
      if (_fileParent(f) == folderId) f,
  ];

  /// The names already used directly inside [folderId].
  Set<String> namesIn(String? folderId) => {
    for (final f in foldersIn(folderId)) f.name,
    for (final f in filesIn(folderId)) f.name,
  };

  /// From the top down to [folderId] itself. Empty for the top.
  List<VaultFolder> pathTo(String? folderId) {
    final out = <VaultFolder>[];
    var at = folder(folderId);
    while (at != null) {
      out.add(at);
      at = folder(_parent[at.id]);
    }
    return out.reversed.toList();
  }

  /// Whether [folderId] is [ancestorId] or anywhere inside it. A folder
  /// can't be moved into such a place.
  bool isInside(String? folderId, String ancestorId) {
    String? at = folderId;
    while (at != null) {
      if (at == ancestorId) return true;
      at = _parent[at];
    }
    return false;
  }

  /// Everything inside [folderId], at any depth, itself not included.
  ({List<VaultFolder> folders, List<VaultFile> files}) contentsOf(
    String folderId,
  ) {
    final inside = <VaultFolder>[];
    final queue = [folderId];
    final ids = {folderId};
    while (queue.isNotEmpty) {
      final at = queue.removeLast();
      for (final f in foldersIn(at)) {
        if (ids.add(f.id)) {
          inside.add(f);
          queue.add(f.id);
        }
      }
    }
    return (
      folders: inside,
      files: [
        for (final f in files)
          if (ids.contains(_fileParent(f))) f,
      ],
    );
  }

  /// The bytes of every file in the vault.
  int get totalSize => files.fold(0, (sum, f) => sum + f.size);

  /// Folders and files whose name contains [query], anywhere in the vault.
  ({List<VaultFolder> folders, List<VaultFile> files}) search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return (folders: const [], files: const []);
    return (
      folders: [
        for (final f in _folders.values)
          if (f.name.toLowerCase().contains(q)) f,
      ],
      files: [
        for (final f in files)
          if (f.name.toLowerCase().contains(q)) f,
      ],
    );
  }
}
