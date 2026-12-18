import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:zero_trust_core/zero_trust_core.dart' show formatBytes;

import '../common/file_types.dart';
import '../common/sorting.dart';
import '../l10n/l10n.dart';
import '../phone/phone_access.dart';
import '../phone/phone_storage.dart';
import 'archive_page.dart';
import 'dialogs.dart';
import 'file_view_page.dart';
import 'phone_actions.dart';
import 'settings_button.dart';
import 'widgets.dart';

/// The phone's own storage: Download, Documents, DCIM and the rest. Not
/// encrypted by this app and never uploaded; "Move to vault" is the way
/// in.
class PhonePage extends ConsumerStatefulWidget {
  const PhonePage({super.key, this.active = true});

  /// Whether this tab is the one showing. Only then does Back go up a
  /// folder here.
  final bool active;

  @override
  ConsumerState<PhonePage> createState() => _PhonePageState();
}

class _PhonePageState extends ConsumerState<PhonePage> {
  String? _path;
  SortBy _sort = SortBy.name;
  bool _hidden = false;
  bool _searching = false;
  String _query = '';
  Timer? _debounce;
  Future<List<PhoneEntry>>? _entries;
  String? _entriesKey;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from Android's settings (access may have changed) or from
    // another app (files may have): look again.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(phoneStateProvider.notifier).refresh();
        _reload();
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _reload() {
    if (mounted) setState(() => _entriesKey = null);
  }

  void _open(String path) => setState(() {
    _path = path;
    _searching = false;
    _query = '';
  });

  /// The listing for what is showing now, read again only when the folder,
  /// the search or "show hidden" changed, or after [_reload].
  Future<List<PhoneEntry>> _load(PhoneStorage storage, String path) {
    final query = _searching ? _query.trim() : '';
    final key = '$path\n$query\n$_hidden';
    if (key != _entriesKey || _entries == null) {
      _entriesKey = key;
      _entries = query.isEmpty
          ? storage.list(path, hidden: _hidden)
          : storage.search(path, query, hidden: _hidden);
    }
    return _entries!;
  }

  Future<void> _newFolder(PhoneStorage storage, String path) async {
    final l = context.l10n;
    final name = await askName(context, title: l.newFolder, action: l.create);
    if (name == null || !mounted) return;
    if (await attempt(context, () => storage.createFolder(path, name))) {
      _reload();
    }
  }

  Future<void> _then(Future<bool> changed) async {
    if (await changed) _reload();
  }

  List<FileAction> _fileActions(PhoneStorage storage, PhoneEntry e) {
    final l = context.l10n;
    return [
      (
        icon: Icons.open_in_new,
        label: l.openInAnotherApp,
        run: (context) async {
          await openPhoneFileElsewhere(context, ref, e);
          return false;
        },
      ),
      (
        icon: Icons.share_outlined,
        label: l.share,
        run: (context) async {
          await sharePhoneFile(context, ref, e);
          return false;
        },
      ),
      (
        icon: Icons.enhanced_encryption_outlined,
        label: l.moveToVault,
        run: (context) =>
            phoneFileToVault(context, ref, storage, e, move: true),
      ),
      (
        icon: Icons.lock_outline,
        label: l.copyToVault,
        run: (context) =>
            phoneFileToVault(context, ref, storage, e, move: false),
      ),
      (
        icon: Icons.drive_file_rename_outline,
        label: l.rename,
        run: (context) => renamePhoneEntry(context, storage, e),
      ),
      (
        icon: Icons.drive_file_move_outline,
        label: l.moveTo,
        run: (context) => transferPhoneEntry(context, storage, e, copy: false),
      ),
      (
        icon: Icons.copy_outlined,
        label: l.copyTo,
        run: (context) async {
          await transferPhoneEntry(context, storage, e, copy: true);
          return false;
        },
      ),
      (
        icon: Icons.folder_zip_outlined,
        label: l.compressToZip,
        run: (context) async {
          await compressPhoneEntry(context, ref, storage, e);
          return false;
        },
      ),
      (
        icon: Icons.delete_outline,
        label: l.delete,
        run: (context) => deletePhoneEntry(context, storage, e),
      ),
    ];
  }

  void _fileMenu(PhoneStorage storage, PhoneEntry e) {
    showActionSheet(
      context,
      title: e.name,
      actions: [
        for (final a in _fileActions(storage, e))
          (
            icon: a.icon,
            label: a.label,
            // Any of them may have changed the folder (a copy lands here).
            onTap: () => a.run(context).then((_) => _reload()),
          ),
      ],
    );
  }

  void _folderMenu(PhoneStorage storage, PhoneEntry e) {
    final l = context.l10n;
    showActionSheet(
      context,
      title: e.name,
      actions: [
        (
          icon: Icons.drive_file_rename_outline,
          label: l.rename,
          onTap: () => _then(renamePhoneEntry(context, storage, e)),
        ),
        (
          icon: Icons.drive_file_move_outline,
          label: l.moveTo,
          onTap: () =>
              _then(transferPhoneEntry(context, storage, e, copy: false)),
        ),
        (
          icon: Icons.copy_outlined,
          label: l.copyTo,
          onTap: () =>
              _then(transferPhoneEntry(context, storage, e, copy: true)),
        ),
        (
          icon: Icons.folder_zip_outlined,
          label: l.compressToZip,
          onTap: () => _then(compressPhoneEntry(context, ref, storage, e)),
        ),
        (
          icon: Icons.delete_outline,
          label: l.delete,
          onTap: () => _then(deletePhoneEntry(context, storage, e)),
        ),
      ],
    );
  }

  Future<void> _view(PhoneStorage storage, PhoneEntry e) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => isZip(e.name)
            ? ArchivePage(
                source: PhoneZip(storage, e),
                actions: _fileActions(storage, e),
              )
            : FileViewPage(
                name: e.name,
                size: e.size,
                mimeType: mimeTypeOf(e.name),
                date: e.modified,
                load: () => File(e.path).readAsBytes(),
                actions: _fileActions(storage, e),
              ),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final state = ref.watch(phoneStateProvider);
    final phone = state.value;
    final storage = phone?.storage;

    if (storage == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l.phone), actions: const [SettingsButton()]),
        body: phone == null
            ? const Center(child: CircularProgressIndicator())
            : phone.root == null
            ? EmptyState(
                icon: Icons.phonelink_off_outlined,
                title: l.phoneUnavailable,
              )
            : EmptyState(
                icon: Icons.folder_outlined,
                title: l.phoneAccessTitle,
                body: l.phoneAccessBody,
                action: FilledButton(
                  key: const ValueKey('allowAccess'),
                  onPressed: () =>
                      ref.read(phoneStateProvider.notifier).request(),
                  child: Text(l.allowAccess),
                ),
              ),
      );
    }

    // A folder deleted meanwhile, or none opened yet: the top.
    final wanted = _path;
    final path =
        wanted != null &&
            storage.contains(wanted) &&
            Directory(wanted).existsSync()
        ? wanted
        : storage.root;
    final atRoot = path == storage.root;
    final searching = _searching;
    final query = _query.trim();

    return PopScope(
      canPop: !widget.active || (atRoot && !searching),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (searching) {
          setState(() {
            _searching = false;
            _query = '';
          });
        } else if (!atRoot) {
          _open(p.dirname(path));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: searching || !atRoot
              ? BackButton(onPressed: () => Navigator.of(context).maybePop())
              : null,
          title: searching
              ? TextField(
                  key: const ValueKey('phoneSearch'),
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: l.searchThisFolder,
                    border: InputBorder.none,
                  ),
                  onChanged: (v) {
                    // Searching walks folders: wait for a pause in typing.
                    _debounce?.cancel();
                    _debounce = Timer(
                      const Duration(milliseconds: 350),
                      () => mounted ? setState(() => _query = v) : null,
                    );
                  },
                )
              : Text(atRoot ? l.phone : p.basename(path)),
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
            PopupMenuButton<void>(
              tooltip: l.more,
              itemBuilder: (_) => [
                CheckedPopupMenuItem<void>(
                  checked: _hidden,
                  onTap: () => setState(() => _hidden = !_hidden),
                  child: Text(l.showHidden),
                ),
              ],
            ),
            const SettingsButton(),
          ],
        ),
        body: Column(
          children: [
            if (!searching && !atRoot) ...[
              Breadcrumbs(
                steps: [
                  for (final step in storage.pathTo(path))
                    (
                      label: step == storage.root ? l.phone : p.basename(step),
                      onTap: () => _open(step),
                    ),
                ],
              ),
              const Divider(height: 1),
            ],
            Expanded(
              child: FutureBuilder<List<PhoneEntry>>(
                future: _load(storage, path),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return EmptyState(
                      icon: Icons.error_outline,
                      title: l.cantOpenFolder,
                    );
                  }
                  final entries = snapshot.data;
                  if (entries == null ||
                      snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (entries.isEmpty) {
                    return EmptyState(
                      icon: searching
                          ? Icons.search_off
                          : Icons.folder_open_outlined,
                      title: !searching
                          ? l.folderEmpty
                          : query.isEmpty
                          ? l.searchThisFolder
                          : l.nothingFound,
                    );
                  }
                  PhoneEntry same(PhoneEntry e) => e;
                  Sortable of(PhoneEntry e) =>
                      (name: e.name, date: e.modified, size: e.size);
                  final folders = sorted(
                    entries.where((e) => e.isFolder).map(same),
                    _sort == SortBy.largest ? SortBy.name : _sort,
                    of,
                  );
                  final files = sorted(
                    entries.where((e) => !e.isFolder).map(same),
                    _sort,
                    of,
                  );
                  String where(PhoneEntry e) => [
                    for (final step in storage.pathTo(p.dirname(e.path)))
                      step == storage.root ? l.phone : p.basename(step),
                  ].join(' / ');
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 88),
                    children: [
                      for (final e in folders)
                        EntryTile(
                          key: ValueKey(e.path),
                          icon: Icons.folder,
                          folder: true,
                          name: e.name,
                          subtitle: searching && query.isNotEmpty
                              ? where(e)
                              : formatDay(context, e.modified),
                          onTap: () => _open(e.path),
                          onMore: () => _folderMenu(storage, e),
                        ),
                      for (final e in files)
                        EntryTile(
                          key: ValueKey(e.path),
                          icon: iconOf(fileKindOf(e.name)),
                          name: e.name,
                          subtitle: searching && query.isNotEmpty
                              ? where(e)
                              : '${formatBytes(e.size)} · '
                                    '${formatDay(context, e.modified)}',
                          onTap: () => _view(storage, e),
                          onMore: () => _fileMenu(storage, e),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
        floatingActionButton: searching
            ? null
            : FloatingActionButton(
                key: const ValueKey('phoneNewFolder'),
                heroTag: 'phoneNewFolder',
                tooltip: l.newFolder,
                onPressed: () => _newFolder(storage, path),
                child: const Icon(Icons.create_new_folder_outlined),
              ),
      ),
    );
  }
}
