import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../common/file_types.dart';
import '../common/sorting.dart';
import '../common/system.dart';
import '../l10n/l10n.dart';
import '../vault/vault_models.dart';
import '../vault/vault_store.dart';
import '../vault/vault_tree.dart';
import 'archive_page.dart';
import 'dialogs.dart';
import 'phone_actions.dart';
import 'settings_button.dart';
import 'vault_actions.dart';
import 'widgets.dart';

/// The encrypted vault: folders and files that only this account (or, with
/// no account, only this phone) can open.
class VaultPage extends ConsumerStatefulWidget {
  const VaultPage({super.key, this.active = true});

  /// Whether this tab is the one showing. Only then does Back go up a
  /// folder here.
  final bool active;

  @override
  ConsumerState<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends ConsumerState<VaultPage> {
  String? _folderId;
  SortBy _sort = SortBy.name;
  bool _searching = false;
  String _query = '';

  void _open(String? folderId) => setState(() {
    _folderId = folderId;
    _searching = false;
    _query = '';
  });

  Future<void> _newFolder(String? parentId) async {
    final l = context.l10n;
    final repo = ref.read(vaultRepositoryProvider);
    final name = await askName(context, title: l.newFolder, action: l.create);
    if (name == null || !mounted) return;
    await attempt(context, () => repo.createFolder(name, parentId: parentId));
  }

  Future<void> _addFiles(String? parentId) async {
    final l = context.l10n;
    final chooser = ref.read(fileChooserProvider);
    final repo = ref.read(vaultRepositoryProvider);
    final vault = ref.read(vaultControllerProvider.notifier);
    final List<PickedFile> picked;
    try {
      picked = await vault.whileShowingSystemUi(chooser.pick);
    } on Object catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
      return;
    }
    if (picked.isEmpty || !mounted) return;
    final done = await attempt(
      context,
      () => withProgress(
        context,
        message: l.encrypting,
        run: (report) async {
          try {
            for (var i = 0; i < picked.length; i++) {
              report(l.progressOf(i + 1, picked.length));
              await repo.addFile(
                name: picked[i].name,
                parentId: parentId,
                data: picked[i].open(),
                // Encrypting is activity: don't auto-lock under it.
                onProgress: (_) => vault.touch(),
              );
            }
          } finally {
            // The chooser's own copies are not encrypted: remove them.
            await chooser.clear().catchError((Object _) {});
          }
        },
      ),
    );
    if (done && mounted) showMessage(context, l.addedToVault(picked.length));
  }

  void _addMenu(String? parentId) {
    final l = context.l10n;
    showActionSheet(
      context,
      title: l.addToVault,
      actions: [
        (
          icon: Icons.upload_file_outlined,
          label: l.addFiles,
          onTap: () => _addFiles(parentId),
        ),
        (
          icon: Icons.create_new_folder_outlined,
          label: l.newFolder,
          onTap: () => _newFolder(parentId),
        ),
      ],
    );
  }

  void _folderMenu(VaultFolder folder) {
    final l = context.l10n;
    showActionSheet(
      context,
      title: folder.name,
      actions: [
        (
          icon: Icons.drive_file_rename_outline,
          label: l.rename,
          onTap: () => renameVaultFolder(context, ref, folder),
        ),
        (
          icon: Icons.drive_file_move_outline,
          label: l.moveTo,
          onTap: () => moveVaultFolder(context, ref, folder),
        ),
        (
          icon: Icons.delete_outline,
          label: l.delete,
          onTap: () => deleteVaultFolder(context, ref, folder),
        ),
      ],
    );
  }

  void _fileMenu(VaultFile file) {
    showActionSheet(
      context,
      title: file.name,
      actions: [
        for (final a in vaultFileActions(ref, context.l10n, file))
          (icon: a.icon, label: a.label, onTap: () => a.run(context)),
      ],
    );
  }

  void _view(VaultFile file) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => isZip(file.name, file.mimeType)
          ? ArchivePage(
              source: VaultZip(file),
              actions: vaultFileActions(ref, context.l10n, file),
            )
          : VaultFileViewPage(file: file),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final state = ref.watch(vaultTreeProvider);
    final tree = state.value ?? VaultTree.empty;
    // A folder deleted on another device meanwhile: show the top.
    final folder = tree.folder(_folderId);
    final folderId = folder?.id;
    final searching = _searching;
    final query = _query.trim();

    final List<VaultFolder> folders;
    final List<VaultFile> files;
    if (searching && query.isNotEmpty) {
      final found = tree.search(query);
      folders = found.folders;
      files = found.files;
    } else {
      folders = tree.foldersIn(folderId);
      files = tree.filesIn(folderId);
    }
    final sortedFolders = sorted(
      folders,
      // Folders have no size; by size they stay in name order.
      _sort == SortBy.largest ? SortBy.name : _sort,
      (f) => (name: f.name, date: f.createdAt, size: 0),
    );
    final sortedFiles = sorted(
      files,
      _sort,
      (f) => (name: f.name, date: f.date, size: f.size),
    );

    String where(String? parentId) {
      final path = tree.pathTo(tree.folder(parentId)?.id);
      return [l.vault, for (final f in path) f.name].join(' / ');
    }

    Widget body;
    if (state.hasError && !state.hasValue) {
      body = EmptyState(icon: Icons.error_outline, title: l.cantOpenVault);
    } else if (state.isLoading && !state.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (sortedFolders.isEmpty && sortedFiles.isEmpty) {
      body = searching
          ? EmptyState(
              icon: Icons.search_off,
              title: query.isEmpty ? l.searchVaultHint : l.nothingFound,
            )
          : EmptyState(
              icon: Icons.lock_outline,
              title: folderId == null ? l.vaultEmptyTitle : l.folderEmpty,
              body: folderId == null ? l.vaultEmptyBody : null,
            );
    } else {
      body = ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          for (final f in sortedFolders)
            EntryTile(
              key: ValueKey('folder-${f.id}'),
              icon: Icons.folder,
              folder: true,
              name: f.name,
              subtitle: searching
                  ? where(tree.parentOf(f.id))
                  : l.itemCount(
                      tree.foldersIn(f.id).length + tree.filesIn(f.id).length,
                    ),
              onTap: () => _open(f.id),
              onMore: () => _folderMenu(f),
            ),
          for (final f in sortedFiles)
            EntryTile(
              key: ValueKey('file-${f.id}'),
              icon: iconOf(fileKindOf(f.name, f.mimeType)),
              name: f.name,
              subtitle: searching
                  ? where(f.parentId)
                  : '${formatBytes(f.size)} · ${formatDay(context, f.date)}',
              onTap: () => _view(f),
              onMore: () => _fileMenu(f),
            ),
        ],
      );
    }

    return PopScope(
      canPop: !widget.active || (folderId == null && !searching),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (searching) {
          setState(() {
            _searching = false;
            _query = '';
          });
        } else if (folderId != null) {
          _open(tree.parentOf(folderId));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: searching || folderId != null
              ? BackButton(onPressed: () => Navigator.of(context).maybePop())
              : null,
          title: searching
              ? TextField(
                  key: const ValueKey('vaultSearch'),
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l.searchVault,
                    border: InputBorder.none,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                )
              : Text(folder?.name ?? l.vault),
          actions: [
            if (!searching)
              IconButton(
                tooltip: l.search,
                icon: const Icon(Icons.search),
                onPressed: () => setState(() => _searching = true),
              ),
            SortButton(
              value: _sort,
              onChanged: (v) => setState(() => _sort = v),
            ),
            const SettingsButton(),
          ],
        ),
        body: Column(
          children: [
            if (!searching && folderId != null) ...[
              Breadcrumbs(
                steps: [
                  (label: l.vault, onTap: () => _open(null)),
                  for (final f in tree.pathTo(folderId))
                    (label: f.name, onTap: () => _open(f.id)),
                ],
              ),
              const Divider(height: 1),
            ],
            Expanded(child: body),
          ],
        ),
        floatingActionButton: searching
            ? null
            : FloatingActionButton.extended(
                key: const ValueKey('vaultAdd'),
                heroTag: 'vaultAdd',
                onPressed: () => _addMenu(folderId),
                icon: const Icon(Icons.add),
                label: Text(l.add),
              ),
      ),
    );
  }
}
