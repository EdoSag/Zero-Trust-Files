import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:zero_trust_core/zero_trust_core.dart';

import '../archive/zip_reader.dart';
import '../common/names.dart';
import '../l10n/l10n.dart';
import '../phone/phone_storage.dart';
import '../vault/vault_store.dart';

/// Asks for a file or folder name. Null when cancelled. For a file,
/// [selectBaseName] selects the name without its ending, ready to retype.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
  bool selectBaseName = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(
    title: title,
    action: action,
    initial: initial,
    selectBaseName: selectBaseName,
  ),
);

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.initial,
    required this.selectBaseName,
  });

  final String title;
  final String action;
  final String initial;
  final bool selectBaseName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _name;
  NameProblem? _problem;

  @override
  void initState() {
    super.initState();
    final text = widget.initial;
    final ext = p.extension(text);
    final end = widget.selectBaseName && ext != text
        ? text.length - ext.length
        : text.length;
    _name = TextEditingController(text: text)
      ..selection = TextSelection(baseOffset: 0, extentOffset: end);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = nameProblem(_name.text);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(_name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('nameField'),
        controller: _name,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: l.name,
          errorText: switch (_problem) {
            null => null,
            NameProblem.empty => l.nameEmpty,
            NameProblem.slash => l.nameSlash,
            NameProblem.dots => l.nameDots,
            NameProblem.tooLong => l.nameTooLong,
          },
        ),
        onChanged: (_) {
          if (_problem != null) setState(() => _problem = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}

/// A yes-or-no question. [destructive] colours the yes as a delete.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? body,
  required String action,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
    ),
  );
  return yes ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs [run] behind a dialog that can't be dismissed, for work the person
/// has to wait for (encrypting, copying). [run] may report a second line,
/// like "2 of 5".
Future<T> withProgress<T>(
  BuildContext context, {
  required String message,
  required Future<T> Function(void Function(String detail) report) run,
}) async {
  final detail = ValueNotifier<String?>(null);
  final navigator = Navigator.of(context, rootNavigator: true);
  var open = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 24),
            Expanded(
              child: ValueListenableBuilder<String?>(
                valueListenable: detail,
                builder: (context, value, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(message),
                    if (value != null)
                      Text(value, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(() => open = false).ignore();
  try {
    return await run((d) => detail.value = d);
  } finally {
    if (open) navigator.pop();
  }
}

/// What to tell the person when [error] stopped something.
String errorText(AppL10n l, Object error) => switch (error) {
  NameTaken(:final name) => l.nameTaken(name),
  MoveIntoItself() || IntoItself() => l.cantMoveIntoItself,
  StorageLimitExceeded() => l.accountStorageFull,
  VaultIsLocked() => l.vaultLocked,
  AttachmentNotFound() => l.fileNotOnDevice,
  ZipUnreadable() => l.zipUnreadable,
  ZipTooLarge() => l.zipTooLarge,
  ZipItemLocked() => l.zipItemLocked,
  FileSystemException() => l.phoneStorageError,
  _ => l.somethingWentWrong,
};
