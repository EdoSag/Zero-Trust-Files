import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common/sorting.dart';
import '../l10n/l10n.dart';
import '../vault/vault_store.dart';
import '../vault/vault_tree.dart';
import 'dialogs.dart';
import 'widgets.dart';

/// A folder chosen in the vault. `id` null is the top of the vault, which
/// is why the choice is wrapped: no choice at all is a null record.
typedef VaultPlace = ({String? id});

/// Asks where in the vault something should go. [exclude] is a folder that
/// can't be picked or entered (the folder being moved).
Future<VaultPlace?> pickVaultFolder(
  BuildContext context, {
  required String title,
  required String action,
  String? initial,
  String? exclude,
}) => Navigator.of(context).push<VaultPlace>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _VaultFolderPicker(
      title: title,
      action: action,
      initial: initial,
      exclude: exclude,
    ),
  ),
);

class _VaultFolderPicker extends ConsumerStatefulWidget {
  const _VaultFolderPicker({
    required this.title,
    required this.action,
    this.initial,
    this.exclude,
  });

  final String title;
  final String action;
  final String? initial;
  final String? exclude;

  @override
  ConsumerState<_VaultFolderPicker> createState() => _VaultFolderPickerState();
}

class _VaultFolderPickerState extends ConsumerState<_VaultFolderPicker> {
  late String? _at = widget.initial;

  Future<void> _newFolder() async {
    final l = context.l10n;
    final name = await askName(context, title: l.newFolder, action: l.create);
    if (name == null || !mounted) return;
    try {
      final folder = await ref
          .read(vaultRepositoryProvider)
          .createFolder(name, parentId: _at);
      if (mounted) setState(() => _at = folder.id);
    } on Object catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final tree = ref.watch(vaultTreeProvider).value ?? VaultTree.empty;
    // A folder deleted meanwhile, or the one being moved: back to the top.
    final exclude = widget.exclude;
    final at =
        tree.folder(_at) == null ||
            (exclude != null && tree.isInside(_at, exclude))
        ? null
        : _at;
    final folders = sorted(
      tree.foldersIn(at).where((f) => f.id != exclude),
      SortBy.name,
      (f) => (name: f.name, date: f.createdAt, size: 0),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: l.newFolder,
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: _newFolder,
          ),
        ],
      ),
      body: Column(
        children: [
          Breadcrumbs(
            steps: [
              (label: l.vault, onTap: () => setState(() => _at = null)),
              for (final f in tree.pathTo(at))
                (label: f.name, onTap: () => setState(() => _at = f.id)),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: folders.isEmpty
                ? EmptyState(
                    icon: Icons.folder_open_outlined,
                    title: l.noFoldersHere,
                  )
                : ListView(
                    children: [
                      for (final f in folders)
                        EntryTile(
                          icon: Icons.folder,
                          folder: true,
                          name: f.name,
                          onTap: () => setState(() => _at = f.id),
                        ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            key: const ValueKey('pickHere'),
            onPressed: () => Navigator.of(context).pop((id: at)),
            child: Text(widget.action),
          ),
        ),
      ),
    );
  }
}
