import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../common/file_types.dart';
import '../common/names.dart';
import 'parts.dart';
import 'vault_models.dart';
import 'vault_tree.dart';

/// Folders are items with `kind: folder`, files `kind: file`. Both live in
/// the app's encrypted store and sync like every suite app's items; a
/// file's bytes are apart, in the core's encrypted attachments.
final foldersCollection = ZtCollection<VaultFolder>(
  kind: 'folder',
  version: 1,
  fromJson: (id, json, _) => VaultFolder.fromJson(id, json),
  toJson: (f) => f.toJson(),
  idOf: (f) => f.id,
);

final filesCollection = ZtCollection<VaultFile>(
  kind: 'file',
  version: 1,
  fromJson: (id, json, _) => VaultFile.fromJson(id, json),
  toJson: (f) => f.toJson(),
  idOf: (f) => f.id,
);

final vaultFoldersProvider = StreamProvider<List<VaultFolder>>((ref) async* {
  final store = await ref.watch(ztLocalStoreProvider.future);
  if (store is ZtLocalStore) {
    yield* foldersCollection.watch(store);
  } else {
    yield await foldersCollection.list(store);
  }
});

final vaultFilesProvider = StreamProvider<List<VaultFile>>((ref) async* {
  final store = await ref.watch(ztLocalStoreProvider.future);
  if (store is ZtLocalStore) {
    yield* filesCollection.watch(store);
  } else {
    yield await filesCollection.list(store);
  }
});

/// The vault as a tree, kept up to date as items change here or arrive
/// from another device.
final vaultTreeProvider = Provider<AsyncValue<VaultTree>>((ref) {
  final folders = ref.watch(vaultFoldersProvider);
  final files = ref.watch(vaultFilesProvider);
  if (folders.hasError) {
    return AsyncError(folders.error!, folders.stackTrace ?? StackTrace.empty);
  }
  if (files.hasError) {
    return AsyncError(files.error!, files.stackTrace ?? StackTrace.empty);
  }
  final a = folders.value, b = files.value;
  if (a == null || b == null) return const AsyncLoading();
  return AsyncData(VaultTree(a, b));
});

final vaultRepositoryProvider = Provider<VaultRepository>(
  (ref) => VaultRepository(ref),
);

/// Moving a folder into itself or into a folder inside it.
class MoveIntoItself implements Exception {
  const MoveIntoItself();
}

/// A file whose parts don't add up to its size: one is missing or the
/// item is damaged. Never handed back as if it were whole.
class VaultFileDamaged implements Exception {
  const VaultFileDamaged();
}

/// Everything that changes the vault.
class VaultRepository {
  VaultRepository(this._ref, {this.partBytes = vaultPartBytes});

  final Ref _ref;

  /// The size files are cut at. Smaller in tests.
  final int partBytes;

  Future<LocalItemStore> get _store => _ref.read(ztLocalStoreProvider.future);
  SyncController get _sync => _ref.read(ztSyncControllerProvider.notifier);
  Future<ZtAttachments> get _attachments =>
      _ref.read(ztAttachmentsProvider.future);

  /// The vault as it is in the store right now.
  Future<VaultTree> tree() async {
    final store = await _store;
    return VaultTree(
      await foldersCollection.list(store),
      await filesCollection.list(store),
    );
  }

  Future<VaultFolder> createFolder(String name, {String? parentId}) async {
    final store = await _store;
    final tree = await this.tree();
    final folder = VaultFolder(
      id: const Uuid().v4(),
      name: uniqueName(name.trim(), tree.namesIn(parentId)),
      parentId: parentId,
      createdAt: DateTime.now(),
    );
    await foldersCollection.save(_sync, store, folder);
    return folder;
  }

  /// Encrypts [data] on this device, part by part, and adds it as [name]
  /// in [parentId]. [onProgress] hears the bytes encrypted so far. If it
  /// fails partway, the parts already written are removed again.
  Future<VaultFile> addFile({
    required String name,
    String? parentId,
    required Stream<List<int>> data,
    DateTime? modified,
    void Function(int bytes)? onProgress,
  }) async {
    final store = await _store;
    final attachments = await _attachments;
    final parts = <ZtAttachmentRef>[];
    var size = 0;
    try {
      await for (final part in inParts(data, partBytes)) {
        parts.add(await attachments.put(part));
        size += part.length;
        onProgress?.call(size);
      }
      final tree = await this.tree();
      final file = VaultFile(
        id: const Uuid().v4(),
        name: uniqueName(name.trim(), tree.namesIn(parentId)),
        parentId: parentId,
        size: size,
        mimeType: mimeTypeOf(name),
        parts: parts,
        addedAt: DateTime.now(),
        modifiedAt: modified,
      );
      await filesCollection.save(_sync, store, file);
      return file;
    } on Object {
      await attachments.deleteAll(parts).catchError((Object _) {});
      rethrow;
    }
  }

  /// Renames [folder]. A name already used beside it gets " (2)".
  Future<void> renameFolder(VaultFolder folder, String name) async {
    final store = await _store;
    final tree = await this.tree();
    final taken = tree.namesIn(tree.parentOf(folder.id))..remove(folder.name);
    await foldersCollection.save(
      _sync,
      store,
      folder.copyWith(name: uniqueName(name.trim(), taken)),
    );
  }

  Future<void> renameFile(VaultFile file, String name) async {
    final store = await _store;
    final tree = await this.tree();
    final parent = tree.folder(file.parentId)?.id;
    final taken = tree.namesIn(parent)..remove(file.name);
    await filesCollection.save(
      _sync,
      store,
      file.copyWith(name: uniqueName(name.trim(), taken)),
    );
  }

  /// Moves [folder] into [toFolderId] (null: the top). Throws
  /// [MoveIntoItself] for a place inside the folder itself.
  Future<void> moveFolder(VaultFolder folder, String? toFolderId) async {
    final store = await _store;
    final tree = await this.tree();
    if (tree.isInside(toFolderId, folder.id)) throw const MoveIntoItself();
    if (tree.parentOf(folder.id) == toFolderId &&
        folder.parentId == toFolderId) {
      return;
    }
    await foldersCollection.save(
      _sync,
      store,
      folder.copyWith(
        name: uniqueName(folder.name, tree.namesIn(toFolderId)),
        parentId: () => toFolderId,
      ),
    );
  }

  Future<void> moveFile(VaultFile file, String? toFolderId) async {
    final store = await _store;
    final tree = await this.tree();
    if (tree.folder(file.parentId)?.id == toFolderId &&
        file.parentId == toFolderId) {
      return;
    }
    await filesCollection.save(
      _sync,
      store,
      file.copyWith(
        name: uniqueName(file.name, tree.namesIn(toFolderId)),
        parentId: () => toFolderId,
      ),
    );
  }

  /// Deletes [file] and its encrypted bytes, here and in the account.
  Future<void> deleteFile(VaultFile file) async {
    await filesCollection.delete(_sync, file.id);
    await (await _attachments).deleteAll(file.parts);
  }

  /// Deletes [folder] with everything inside it.
  Future<void> deleteFolder(VaultFolder folder) async {
    final inside = (await tree()).contentsOf(folder.id);
    for (final f in inside.files) {
      await deleteFile(f);
    }
    for (final f in inside.folders) {
      await foldersCollection.delete(_sync, f.id);
    }
    await foldersCollection.delete(_sync, folder.id);
  }

  /// [file] decrypted, a part at a time, in order. Ends with
  /// [VaultFileDamaged] when the parts don't add up to the file.
  Stream<Uint8List> read(VaultFile file) async* {
    final attachments = await _attachments;
    var size = 0;
    for (final part in file.parts) {
      final bytes = await attachments.read(part);
      size += bytes.length;
      yield bytes;
    }
    if (size != file.size) throw const VaultFileDamaged();
  }

  /// The whole of [file] in memory. Only for files small enough to show.
  Future<Uint8List> readAll(VaultFile file) async {
    final out = BytesBuilder(copy: false);
    await for (final part in read(file)) {
      out.add(part);
    }
    return out.takeBytes();
  }

  /// Writes [file], decrypted, to [target]. A half-written file is removed
  /// if a part can't be read.
  Future<void> exportTo(VaultFile file, File target) async {
    final sink = target.openWrite();
    try {
      await for (final part in read(file)) {
        sink.add(part);
        await sink.flush();
      }
      await sink.close();
    } on Object {
      await sink.close().catchError((Object _) {});
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }
}
