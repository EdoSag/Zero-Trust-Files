import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:zero_trust_core/zero_trust_core.dart' show formatBytes;

import '../common/file_types.dart';
import '../l10n/l10n.dart';
import 'widgets.dart';

/// Something the viewer offers for the open file. [run] answers true when
/// the file is no longer what the page shows (renamed, moved, deleted), so
/// the page closes.
typedef FileAction = ({
  IconData icon,
  String label,
  Future<bool> Function(BuildContext context) run,
});

/// The largest picture and the longest text the viewer loads into memory.
const maxImageBytes = 40 * 1000 * 1000;
const maxTextBytes = 1000 * 1000;

/// Opens one file, from the vault or from the phone: pictures and text are
/// shown here, on the phone itself; anything else shows what it is and
/// what can be done with it.
class FileViewPage extends StatefulWidget {
  const FileViewPage({
    super.key,
    required this.name,
    required this.size,
    this.mimeType,
    required this.date,
    required this.load,
    required this.actions,
  });

  final String name;
  final int size;
  final String? mimeType;
  final DateTime date;

  /// The whole file. Only called for a picture or text small enough.
  final Future<Uint8List> Function() load;
  final List<FileAction> actions;

  @override
  State<FileViewPage> createState() => _FileViewPageState();
}

enum _Show { image, text, details }

class _FileViewPageState extends State<FileViewPage> {
  late final _Show _show;
  Future<Uint8List>? _bytes;

  @override
  void initState() {
    super.initState();
    _show = switch (widget) {
      FileViewPage(:final name, :final mimeType, :final size)
          when canShowImage(name, mimeType) && size <= maxImageBytes =>
        _Show.image,
      FileViewPage(:final name, :final mimeType, :final size)
          when canShowText(name, mimeType) && size <= maxTextBytes =>
        _Show.text,
      _ => _Show.details,
    };
    if (_show != _Show.details) _bytes = widget.load();
  }

  Future<void> _run(FileAction action) async {
    final close = await action.run(context);
    if (close && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name, overflow: TextOverflow.ellipsis),
        actions: [
          if (_show != _Show.details)
            PopupMenuButton<FileAction>(
              tooltip: l.more,
              onSelected: _run,
              itemBuilder: (_) => [
                for (final a in widget.actions)
                  PopupMenuItem(
                    value: a,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(a.icon),
                      title: Text(a.label),
                    ),
                  ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: _show == _Show.details
            ? _details(context)
            : FutureBuilder<Uint8List>(
                future: _bytes,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _details(context, note: l.cantShowFile);
                  }
                  final bytes = snapshot.data;
                  if (bytes == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _show == _Show.image
                      ? InteractiveViewer(
                          maxScale: 8,
                          child: Center(
                            child: Image.memory(
                              bytes,
                              errorBuilder: (context, _, _) =>
                                  _details(context, note: l.cantShowFile),
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: SizedBox(
                            width: double.infinity,
                            child: SelectableText(
                              utf8.decode(bytes, allowMalformed: true),
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                          ),
                        );
                },
              ),
      ),
    );
  }

  Widget _details(BuildContext context, {String? note}) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Icon(
            iconOf(fileKindOf(widget.name, widget.mimeType)),
            size: 72,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            widget.name,
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            '${formatBytes(widget.size)} · ${formatDay(context, widget.date)}',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          if (note != null) ...[
            const SizedBox(height: 12),
            Text(
              note,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
          for (final a in widget.actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilledButton.tonalIcon(
                onPressed: () => _run(a),
                icon: Icon(a.icon),
                label: Text(a.label),
              ),
            ),
        ],
      ),
    );
  }
}
