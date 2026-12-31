import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../common/sorting.dart';
import '../l10n/l10n.dart';
import '../phone/phone_storage.dart';
import 'dialogs.dart';
import 'widgets.dart';

/// Asks for a folder in the phone's storage. Null when cancelled.
Future<String?> pickPhoneFolder(
  BuildContext context, {
  required PhoneStorage storage,
  required String title,
  required String action,
  String? initial,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _PhoneFolderPicker(
      storage: storage,
      title: title,
      action: action,
      initial: initial,
    ),
  ),
);

class _PhoneFolderPicker extends StatefulWidget {
  const _PhoneFolderPicker({
    required this.storage,
    required this.title,
    required this.action,
    this.initial,
  });

  final PhoneStorage storage;
  final String title;
  final String action;
  final String? initial;

  @override
  State<_PhoneFolderPicker> createState() => _PhoneFolderPickerState();
}

class _PhoneFolderPickerState extends State<_PhoneFolderPicker> {
  late String _at;
  late Future<List<PhoneEntry>> _folders;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _at =
        initial != null &&
            widget.storage.contains(initial) &&
            Directory(initial).existsSync()
        ? p.normalize(initial)
        : widget.storage.root;
    _folders = _load();
  }

  Future<List<PhoneEntry>> _load() async => sorted(
    (await widget.storage.list(_at)).where((e) => e.isFolder),
    SortBy.name,
    (e) => (name: e.name, date: e.modified, size: 0),
  );

  void _go(String path) => setState(() {
    _at = path;
    _folders = _load();
  });

  Future<void> _newFolder() async {
    final l = context.l10n;
    final name = await askName(context, title: l.newFolder, action: l.create);
    if (name == null || !mounted) return;
    try {
      _go(await widget.storage.createFolder(_at, name));
    } on Object catch (e) {
      if (mounted) showMessage(context, errorText(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final storage = widget.storage;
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
              for (final path in storage.pathTo(_at))
                (
                  label: path == storage.root ? l.phone : p.basename(path),
                  onTap: () => _go(path),
                ),
            ],
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<List<PhoneEntry>>(
              future: _folders,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(
                    icon: Icons.error_outline,
                    title: l.cantOpenFolder,
                  );
                }
                final folders = snapshot.data;
                if (folders == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (folders.isEmpty) {
                  return EmptyState(
                    icon: Icons.folder_open_outlined,
                    title: l.noFoldersHere,
                  );
                }
                return ListView(
                  children: [
                    for (final f in folders)
                      EntryTile(
                        icon: Icons.folder,
                        folder: true,
                        name: f.name,
                        onTap: () => _go(f.path),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            key: const ValueKey('pickHere'),
            onPressed: () => Navigator.of(context).pop(_at),
            child: Text(widget.action),
          ),
        ),
      ),
    );
  }
}
