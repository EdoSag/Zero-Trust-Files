import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:zero_trust_core/zero_trust_core.dart';

import '../archive/zip_files.dart';
import '../common/file_types.dart';
import '../common/system.dart';
import '../l10n/l10n.dart';
import '../phone/phone_access.dart';
import '../phone/phone_storage.dart';
import '../vault/vault_store.dart';
import 'dialogs.dart';
import 'phone_folder_picker.dart';
import 'vault_folder_picker.dart';

/// The phone's storage, or null after telling the person why it can't be
/// used yet (and offering Android's "All files access" screen).
Future<PhoneStorage?> phoneStorageOrAsk(
  BuildContext context,
  WidgetRef ref,
) async {
  final l = context.l10n;
  final controller = ref.read(phoneStateProvider.notifier);
  await controller.refresh();
  final state = await ref.read(phoneStateProvider.future);
  if (state.storage != null) return state.storage;
  if (!context.mounted) return null;
  if (state.root == null) {
    showMessage(context, l.phoneUnavailable);
    return null;
  }
  final allow = await confirm(
    context,
    title: l.phoneAccessTitle,
    body: l.phoneAccessBody,
    action: l.allowAccess,
  );
  if (allow) await controller.request();
  return null;
}

/// Runs [run]; on failure says why. True when it went through.
Future<bool> attempt(BuildContext context, Future<void> Function() run) async {
  final l = context.l10n;
  try {
    await run();
    return true;
  } on Object catch (e) {
    if (context.mounted) showMessage(context, errorText(l, e));
    return false;
  }
}

Future<bool> renamePhoneEntry(
  BuildContext context,
  PhoneStorage storage,
  PhoneEntry entry,
) async {
  final l = context.l10n;
  final name = await askName(
    context,
    title: l.rename,
    action: l.rename,
    initial: entry.name,
    selectBaseName: !entry.isFolder,
  );
  if (name == null || name == entry.name || !context.mounted) return false;
  return attempt(context, () => storage.rename(entry.path, name));
}

Future<bool> deletePhoneEntry(
  BuildContext context,
  PhoneStorage storage,
  PhoneEntry entry,
) async {
  final l = context.l10n;
  final yes = await confirm(
    context,
    title: l.deleteTitle(entry.name),
    body: entry.isFolder ? l.deletePhoneFolderBody : l.deletePhoneFileBody,
    action: l.delete,
    destructive: true,
  );
  if (!yes || !context.mounted) return false;
  return attempt(context, () => storage.delete(entry.path));
}

/// Moves ([copy] false) or copies the entry to a folder the person picks.
Future<bool> transferPhoneEntry(
  BuildContext context,
  PhoneStorage storage,
  PhoneEntry entry, {
  required bool copy,
}) async {
  final l = context.l10n;
  final to = await pickPhoneFolder(
    context,
    storage: storage,
    title: copy ? l.copyTo : l.moveTo,
    action: copy ? l.copyHere : l.moveHere,
    initial: p.dirname(entry.path),
  );
  if (to == null || !context.mounted) return false;
  return attempt(
    context,
    () => withProgress(
      context,
      message: copy ? l.copying : l.moving,
      run: (_) =>
          copy ? storage.copy(entry.path, to) : storage.move(entry.path, to),
    ),
  );
}

Future<void> sharePhoneFile(
  BuildContext context,
  WidgetRef ref,
  PhoneEntry entry,
) async {
  final vault = ref.read(vaultControllerProvider.notifier);
  final share = ref.read(shareFilesProvider);
  await attempt(
    context,
    () => vault.whileShowingSystemUi(() => share([entry.path])),
  );
}

Future<void> openPhoneFileElsewhere(
  BuildContext context,
  WidgetRef ref,
  PhoneEntry entry,
) async {
  final l = context.l10n;
  final opened = await ref
      .read(phoneAccessProvider)
      .open(entry.path, mimeType: mimeTypeOf(entry.name));
  if (!opened && context.mounted) showMessage(context, l.noAppToOpen);
}

/// Encrypts the phone file into a vault folder the person picks. With
/// [move], the original is deleted from the phone, but only once the
/// encrypted copy is safely in the vault.
Future<bool> phoneFileToVault(
  BuildContext context,
  WidgetRef ref,
  PhoneStorage storage,
  PhoneEntry entry, {
  required bool move,
}) async {
  final l = context.l10n;
  final repo = ref.read(vaultRepositoryProvider);
  final vault = ref.read(vaultControllerProvider.notifier);
  final place = await pickVaultFolder(
    context,
    title: move ? l.moveToVault : l.copyToVault,
    action: move ? l.moveHere : l.copyHere,
  );
  if (place == null || !context.mounted) return false;
  final done = await attempt(
    context,
    () => withProgress(
      context,
      message: l.encrypting,
      run: (report) async {
        await repo.addFile(
          name: entry.name,
          parentId: place.id,
          data: File(entry.path).openRead(),
          modified: entry.modified,
          onProgress: (bytes) {
            // Encrypting a large file is activity: don't auto-lock under it.
            vault.touch();
            report(
              l.progressBytes(formatBytes(bytes), formatBytes(entry.size)),
            );
          },
        );
        if (move) await storage.delete(entry.path);
      },
    ),
  );
  if (done && context.mounted) {
    showMessage(context, move ? l.movedToVault : l.copiedToVault);
  }
  return done && move;
}

/// Packs the file or folder into a new zip beside it ("photos.zip"; a name
/// already used gets " (2)"). True when the zip was made.
Future<bool> compressPhoneEntry(
  BuildContext context,
  WidgetRef ref,
  PhoneStorage storage,
  PhoneEntry entry,
) async {
  final l = context.l10n;
  final zips = ref.read(zipFilesProvider);
  String? made;
  final done = await attempt(
    context,
    () => withProgress(
      context,
      message: l.compressing,
      run: (_) async {
        final base = entry.isFolder
            ? entry.name
            : p.basenameWithoutExtension(entry.name);
        final target = await storage.freePath(
          p.dirname(entry.path),
          '${base.isEmpty ? entry.name : base}.zip',
        );
        await zips.create(entry.path, target);
        made = p.basename(target);
      },
    ),
  );
  if (done && context.mounted) showMessage(context, l.savedAs(made ?? ''));
  return done;
}
