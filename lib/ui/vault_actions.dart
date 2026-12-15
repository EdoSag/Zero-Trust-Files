import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:zero_trust_core/zero_trust_core.dart';

import '../common/file_types.dart';
import '../common/system.dart';
import '../common/temp_files.dart';
import '../l10n/l10n.dart';
import '../phone/phone_access.dart';
import '../vault/vault_models.dart';
import '../vault/vault_store.dart';
import 'dialogs.dart';
import 'file_view_page.dart';
import 'phone_actions.dart';
import 'phone_folder_picker.dart';
import 'vault_folder_picker.dart';

Future<bool> renameVaultFile(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final name = await askName(
    context,
    title: l.rename,
    action: l.rename,
    initial: file.name,
    selectBaseName: true,
  );
  if (name == null || name == file.name || !context.mounted) return false;
  return attempt(context, () => repo.renameFile(file, name));
}

Future<bool> renameVaultFolder(
  BuildContext context,
  WidgetRef ref,
  VaultFolder folder,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final name = await askName(
    context,
    title: l.rename,
    action: l.rename,
    initial: folder.name,
  );
  if (name == null || name == folder.name || !context.mounted) return false;
  return attempt(context, () => repo.renameFolder(folder, name));
}

Future<bool> moveVaultFile(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final place = await pickVaultFolder(
    context,
    title: l.moveTo,
    action: l.moveHere,
    initial: file.parentId,
  );
  if (place == null || !context.mounted) return false;
  return attempt(context, () => repo.moveFile(file, place.id));
}

Future<bool> moveVaultFolder(
  BuildContext context,
  WidgetRef ref,
  VaultFolder folder,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final place = await pickVaultFolder(
    context,
    title: l.moveTo,
    action: l.moveHere,
    initial: folder.parentId,
    exclude: folder.id,
  );
  if (place == null || !context.mounted) return false;
  return attempt(context, () => repo.moveFolder(folder, place.id));
}

Future<bool> deleteVaultFile(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final yes = await confirm(
    context,
    title: l.deleteTitle(file.name),
    body: l.deleteVaultFileBody,
    action: l.delete,
    destructive: true,
  );
  if (!yes || !context.mounted) return false;
  return attempt(context, () => repo.deleteFile(file));
}

Future<bool> deleteVaultFolder(
  BuildContext context,
  WidgetRef ref,
  VaultFolder folder,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final inside = (await repo.tree()).contentsOf(folder.id).files.length;
  if (!context.mounted) return false;
  final yes = await confirm(
    context,
    title: l.deleteTitle(folder.name),
    body: l.deleteVaultFolderBody(inside),
    action: l.delete,
    destructive: true,
  );
  if (!yes || !context.mounted) return false;
  return attempt(
    context,
    () => withProgress(
      context,
      message: l.deleting,
      run: (_) => repo.deleteFolder(folder),
    ),
  );
}

/// A decrypted copy of [file] in the app's private cache, for another app.
Future<File> _decrypted(
  BuildContext context,
  VaultRepository repo,
  TempFiles temp,
  VaultFile file,
) => withProgress(
  context,
  message: context.l10n.decrypting,
  run: (_) async {
    final copy = await temp.create(file.name);
    await repo.exportTo(file, copy);
    return copy;
  },
);

Future<void> shareVaultFile(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final repo = ref.read(vaultRepositoryProvider);
  final temp = ref.read(tempFilesProvider);
  final vault = ref.read(vaultControllerProvider.notifier);
  final share = ref.read(shareFilesProvider);
  await attempt(context, () async {
    final copy = await _decrypted(context, repo, temp, file);
    try {
      await vault.whileShowingSystemUi(() => share([copy.path]));
    } finally {
      if (await copy.exists()) await copy.delete();
    }
  });
}

/// Hands a decrypted copy to another app, after saying so.
Future<void> openVaultFileElsewhere(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final temp = ref.read(tempFilesProvider);
  final access = ref.read(phoneAccessProvider);
  final yes = await confirm(
    context,
    title: l.openInAnotherApp,
    body: l.openElsewhereBody,
    action: l.open,
  );
  if (!yes || !context.mounted) return;
  await attempt(context, () async {
    final copy = await _decrypted(context, repo, temp, file);
    final opened = await access.open(
      copy.path,
      mimeType: file.mimeType ?? mimeTypeOf(file.name),
    );
    if (!opened) {
      if (await copy.exists()) await copy.delete();
      if (context.mounted) showMessage(context, l.noAppToOpen);
    }
  });
}

/// Writes a decrypted copy into a phone folder the person picks.
Future<void> saveVaultFileToPhone(
  BuildContext context,
  WidgetRef ref,
  VaultFile file,
) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final storage = await phoneStorageOrAsk(context, ref);
  if (storage == null || !context.mounted) return;
  final folder = await pickPhoneFolder(
    context,
    storage: storage,
    title: l.saveToPhone,
    action: l.saveHere,
    initial: p.join(storage.root, 'Download'),
  );
  if (folder == null || !context.mounted) return;
  String? saved;
  final done = await attempt(
    context,
    () => withProgress(
      context,
      message: l.decrypting,
      run: (_) async {
        final path = await storage.freePath(folder, file.name);
        await repo.exportTo(file, File(path));
        saved = p.basename(path);
      },
    ),
  );
  if (done && context.mounted) showMessage(context, l.savedAs(saved ?? ''));
}

/// What the viewer offers for a vault file.
List<FileAction> vaultFileActions(WidgetRef ref, AppL10n l, VaultFile file) => [
  (
    icon: Icons.open_in_new,
    label: l.openInAnotherApp,
    run: (context) async {
      await openVaultFileElsewhere(context, ref, file);
      return false;
    },
  ),
  (
    icon: Icons.share_outlined,
    label: l.share,
    run: (context) async {
      await shareVaultFile(context, ref, file);
      return false;
    },
  ),
  (
    icon: Icons.download_outlined,
    label: l.saveToPhone,
    run: (context) async {
      await saveVaultFileToPhone(context, ref, file);
      return false;
    },
  ),
  (
    icon: Icons.drive_file_rename_outline,
    label: l.rename,
    run: (context) => renameVaultFile(context, ref, file),
  ),
  (
    icon: Icons.drive_file_move_outline,
    label: l.moveTo,
    run: (context) => moveVaultFile(context, ref, file),
  ),
  (
    icon: Icons.delete_outline,
    label: l.delete,
    run: (context) => deleteVaultFile(context, ref, file),
  ),
];

/// The viewer for one vault file.
class VaultFileViewPage extends ConsumerWidget {
  const VaultFileViewPage({super.key, required this.file});

  final VaultFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FileViewPage(
    name: file.name,
    size: file.size,
    mimeType: file.mimeType,
    date: file.date,
    load: () => ref.read(vaultRepositoryProvider).readAll(file),
    actions: vaultFileActions(ref, context.l10n, file),
  );
}
