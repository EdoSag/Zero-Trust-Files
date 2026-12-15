import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../l10n/l10n.dart';
import '../phone/phone_access.dart';
import '../vault/vault_store.dart';

/// The suite's settings screen, with what is Files' own: how much the
/// vault holds, and the phone's "All files access".
class FilesSettingsPage extends ConsumerWidget {
  const FilesSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final tree = ref.watch(vaultTreeProvider).value;
    final phone = ref.watch(phoneStateProvider).value;
    return ZtSettingsPage(
      showSyncStatus: true,
      showStorageUsage: true,
      onSignedOut: () => Navigator.of(context).popUntil((r) => r.isFirst),
      onOpenUrl: (url) => launchUrl(url, mode: LaunchMode.externalApplication),
      privacyPolicyUrl: Uri.parse('https://zerotrust.bz/privacy/'),
      termsUrl: Uri.parse('https://zerotrust.bz/terms/'),
      supportUrl: Uri.parse('https://zerotrust.bz/support/'),
      appSection: [
        ListTile(
          key: const ValueKey('vaultSize'),
          leading: const Icon(Icons.lock_outline),
          title: Text(l.vault),
          subtitle: Text(
            tree == null
                ? l.loading
                : l.vaultHolds(tree.files.length, formatBytes(tree.totalSize)),
          ),
        ),
        if (phone?.root != null)
          ListTile(
            key: const ValueKey('phoneAccess'),
            leading: const Icon(Icons.folder_outlined),
            title: Text(l.phoneAccessSetting),
            subtitle: Text(phone!.granted ? l.phoneAccessOn : l.phoneAccessOff),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => ref.read(phoneStateProvider.notifier).request(),
          ),
      ],
    );
  }
}
