import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:zero_trust_core/zero_trust_core.dart';

import '../archive/zip_files.dart';
import '../archive/zip_reader.dart';
import '../archive/zip_tree.dart';
import '../common/file_types.dart';
import '../common/temp_files.dart';
import '../l10n/l10n.dart';
import '../phone/phone_access.dart';
import '../phone/phone_storage.dart';
import '../vault/vault_models.dart';
import '../vault/vault_store.dart';
import 'dialogs.dart';
import 'file_view_page.dart';
import 'phone_actions.dart';
import 'phone_folder_picker.dart';
import 'vault_folder_picker.dart';
import 'widgets.dart';

/// Where an open zip is: on the phone, or in the vault. What comes out of
/// a vault zip goes back into the vault, encrypted, never onto the phone's
/// shared storage.
sealed class ZipSource {
  const ZipSource();
  String get name;
}

class PhoneZip extends ZipSource {
  const PhoneZip(this.storage, this.entry);
  final PhoneStorage storage;
  final PhoneEntry entry;
  @override
  String get name => entry.name;
}

class VaultZip extends ZipSource {
  const VaultZip(this.file);
  final VaultFile file;
  @override
  String get name => file.name;
}

/// Whether the viewer opens [name] as a zip.
bool isZip(String name, [String? mimeType]) =>
    (mimeType ?? mimeTypeOf(name)) == 'application/zip' ||
    p.extension(name).toLowerCase() == '.zip';

/// What a zip holds, as folders and files to look through, open and
/// unpack. [actions] are those of the zip file itself (rename, delete…).
class ArchivePage extends ConsumerStatefulWidget {
  const ArchivePage({super.key, required this.source, required this.actions});

  final ZipSource source;
  final List<FileAction> actions;

  @override
  ConsumerState<ArchivePage> createState() => _ArchivePageState();
}

typedef _Open = ({String path, ZipTree tree});

class _ArchivePageState extends ConsumerState<ArchivePage> {
  late final Future<_Open> _open = _prepare();

  /// A vault zip's decrypted copy, in the app's private cache, while the
  /// page is open.
  File? _plain;
  TempFiles? _temp;
  List<String> _at = const [];

  ZipFiles get _zips => ref.read(zipFilesProvider);

  Future<_Open> _prepare() async {
    final String path;
    switch (widget.source) {
      case PhoneZip(:final entry):
        path = entry.path;
      case VaultZip(:final file):
        final temp = ref.read(tempFilesProvider);
        _temp = temp;
        final plain = _plain = await temp.work(file.name);
        await ref.read(vaultRepositoryProvider).exportTo(file, plain);
        path = plain.path;
    }
    return (path: path, tree: await _zips.open(path));
  }

  @override
  void dispose() {
    final plain = _plain;
    if (plain != null) _temp?.discard(plain);
    super.dispose();
  }

  bool get _inVault => widget.source is VaultZip;

  Future<void> _runZipAction(FileAction action) async {
    final close = await action.run(context);
    if (close && mounted) Navigator.of(context).pop();
  }

  // Unpacking -------------------------------------------------------------

  String _doneText(AppL10n l, String said, int locked) =>
      locked == 0 ? said : '$said ${l.lockedLeftOut(locked)}';

  Future<void> _toPhone(
    String zipPath,
    ZipNode node, {
    required bool here,
  }) async {
    final l = context.l10n;
    final source = widget.source;
    if (source is! PhoneZip) return;
    final storage = source.storage;
    final folder = here
        ? p.dirname(source.entry.path)
        : await pickPhoneFolder(
            context,
            storage: storage,
            title: l.extractToPhone,
            action: l.extractHere,
            initial: p.dirname(source.entry.path),
          );
    if (folder == null || !mounted) return;
    Extracted? done;
    final ok = await attempt(
      context,
      () => withProgress(
        context,
        message: l.extracting,
        run: (report) async {
          done = await extractToPhone(
            zips: _zips,
            storage: storage,
            zipPath: zipPath,
            zipName: source.name,
            node: node,
            toFolder: folder,
            onProgress: (bytes) => report(
              l.progressBytes(formatBytes(bytes), formatBytes(node.size)),
            ),
          );
        },
      ),
    );
    final result = done;
    if (ok && result != null && mounted) {
      showMessage(
        context,
        _doneText(l, l.extractedTo(result.name), result.lockedLeftOut),
      );
    }
  }

  Future<void> _toVault(String zipPath, ZipNode node) async {
    final l = context.l10n;
    final place = await pickVaultFolder(
      context,
      title: l.extractToVault,
      action: l.extractHere,
    );
    if (place == null || !mounted) return;
    final vault = ref.read(vaultControllerProvider.notifier);
    Extracted? done;
    final ok = await attempt(
      context,
      () => withProgress(
        context,
        message: l.extracting,
        run: (report) async {
          done = await extractToVault(
            zips: _zips,
            repo: ref.read(vaultRepositoryProvider),
            temp: ref.read(tempFilesProvider),
            zipPath: zipPath,
            zipName: widget.source.name,
            node: node,
            parentId: place.id,
            onProgress: (bytes) {
              // Long work is activity: don't auto-lock under it.
              vault.touch();
              report(
                l.progressBytes(formatBytes(bytes), formatBytes(node.size)),
              );
            },
          );
        },
      ),
    );
    final result = done;
    if (ok && result != null && mounted) {
      showMessage(
        context,
        _doneText(l, l.extractedToVault, result.lockedLeftOut),
      );
    }
  }

  /// The ways to unpack [node]: a phone zip into a phone folder or the
  /// vault; a vault zip only into the vault.
  List<SheetAction> _extractChoices(String zipPath, ZipNode node) {
    final l = context.l10n;
    return [
      if (!_inVault && node.parent == null)
        (
          icon: Icons.unarchive_outlined,
          label: l.extractHere,
          onTap: () => _toPhone(zipPath, node, here: true),
        ),
      if (!_inVault)
        (
          icon: Icons.folder_open_outlined,
          label: l.extractToPhone,
          onTap: () => _toPhone(zipPath, node, here: false),
        ),
      (
        icon: Icons.enhanced_encryption_outlined,
        label: l.extractToVault,
        onTap: () => _toVault(zipPath, node),
      ),
    ];
  }

  void _extractMenu(String zipPath, ZipNode node) => showActionSheet(
    context,
    title: node.parent == null ? widget.source.name : node.name,
    actions: _extractChoices(zipPath, node),
  );

  // Opening a file ------------------------------------------------------

  /// Hands [node], unpacked into the app's cache, to another app. For a
  /// vault zip that is a plain copy, so it says so first, as for any vault
  /// file. The copy is removed at the next lock or start.
  Future<void> _openElsewhere(String zipPath, ZipNode node) async {
    final l = context.l10n;
    if (_inVault) {
      final yes = await confirm(
        context,
        title: l.openInAnotherApp,
        body: l.openElsewhereBody,
        action: l.open,
      );
      if (!yes || !mounted) return;
    }
    final temp = ref.read(tempFilesProvider);
    final access = ref.read(phoneAccessProvider);
    await attempt(context, () async {
      final item = node.item!;
      checkExtraction([item]);
      final copy = await withProgress(
        context,
        message: l.extracting,
        run: (_) async {
          final copy = await temp.create(node.name);
          await _zips.extract(zipPath, [(item.index, copy.path)]);
          return copy;
        },
      );
      final opened = await access.open(
        copy.path,
        mimeType: mimeTypeOf(node.name),
      );
      if (!opened) {
        await temp.discard(copy);
        if (mounted) showMessage(context, l.noAppToOpen);
      }
    });
  }

  List<FileAction> _fileActions(String zipPath, ZipNode node) {
    final l = context.l10n;
    FileAction wrap(SheetAction a) => (
      icon: a.icon,
      label: a.label,
      run: (_) async {
        a.onTap();
        return false;
      },
    );
    return [
      (
        icon: Icons.open_in_new,
        label: l.openInAnotherApp,
        run: (_) async {
          await _openElsewhere(zipPath, node);
          return false;
        },
      ),
      for (final a in _extractChoices(zipPath, node)) wrap(a),
    ];
  }

  void _view(String zipPath, ZipNode node) {
    final item = node.item!;
    if (item.locked) {
      showMessage(context, context.l10n.zipItemLocked);
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FileViewPage(
          name: node.name,
          size: item.size,
          mimeType: mimeTypeOf(node.name),
          date: item.modified ?? DateTime.now(),
          load: () => _zips.read(
            zipPath,
            item,
            maxBytes: canShowImage(node.name) ? maxImageBytes : maxTextBytes,
          ),
          actions: _fileActions(zipPath, node),
        ),
      ),
    );
  }

  // The page ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<_Open>(
      future: _open,
      builder: (context, snap) {
        final open = snap.data;
        final folder = open?.tree.folderAt(_at) ?? open?.tree.root;
        return PopScope(
          canPop: _at.isEmpty,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _at.isNotEmpty) {
              setState(() => _at = _at.sublist(0, _at.length - 1));
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(widget.source.name),
              actions: [
                if (open != null && folder != null)
                  IconButton(
                    key: const ValueKey('zipExtractAll'),
                    tooltip: l.extractAll,
                    icon: const Icon(Icons.unarchive_outlined),
                    onPressed: () => _extractMenu(open.path, open.tree.root),
                  ),
                if (widget.actions.isNotEmpty)
                  PopupMenuButton<FileAction>(
                    tooltip: l.more,
                    onSelected: _runZipAction,
                    itemBuilder: (_) => [
                      for (final a in widget.actions)
                        PopupMenuItem(
                          value: a,
                          child: ListTile(
                            leading: Icon(a.icon),
                            title: Text(a.label),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            body: switch (snap) {
              AsyncSnapshot(:final error?) => EmptyState(
                icon: Icons.folder_zip_outlined,
                title: switch (error) {
                  ZipUnreadable() || ZipTooLarge() => errorText(l, error),
                  _ => l.zipUnreadable,
                },
              ),
              _ when open == null || folder == null => const Center(
                child: CircularProgressIndicator(),
              ),
              _ => _list(context, open.path, open.tree, folder),
            },
          ),
        );
      },
    );
  }

  Widget _list(
    BuildContext context,
    String zipPath,
    ZipTree tree,
    ZipNode folder,
  ) {
    final l = context.l10n;
    final folders = folder.folders
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final files = folder.files
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return Column(
      children: [
        Breadcrumbs(
          steps: [
            (label: widget.source.name, onTap: () => setState(() => _at = [])),
            for (final (i, name) in _at.indexed)
              (
                label: name,
                onTap: () => setState(() => _at = _at.sublist(0, i + 1)),
              ),
          ],
        ),
        if (tree.leftOut > 0 && _at.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              l.zipLeftOut(tree.leftOut),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: folders.isEmpty && files.isEmpty
              ? EmptyState(icon: Icons.folder_zip_outlined, title: l.zipEmpty)
              : ListView(
                  children: [
                    for (final f in folders)
                      EntryTile(
                        icon: Icons.folder_outlined,
                        folder: true,
                        name: f.name,
                        subtitle: formatBytes(f.size),
                        onTap: () => setState(() => _at = [..._at, f.name]),
                        onMore: () => _extractMenu(zipPath, f),
                      ),
                    for (final f in files)
                      EntryTile(
                        icon: f.item!.locked
                            ? Icons.lock_outline
                            : iconOf(fileKindOf(f.name)),
                        name: f.name,
                        subtitle: [
                          formatBytes(f.item!.size),
                          if (f.modified case final date?)
                            formatDay(context, date),
                        ].join(' · '),
                        onTap: () => _view(zipPath, f),
                        onMore: f.item!.locked
                            ? null
                            : () => showActionSheet(
                                context,
                                title: f.name,
                                actions: [
                                  for (final a in _fileActions(zipPath, f))
                                    (
                                      icon: a.icon,
                                      label: a.label,
                                      onTap: () => a.run(context),
                                    ),
                                ],
                              ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
