import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../l10n/l10n.dart';
import 'phone_page.dart';
import 'vault_page.dart';

/// Files once unlocked: the vault and the phone's storage, side by side.
class FilesHome extends ConsumerStatefulWidget {
  const FilesHome({super.key});

  @override
  ConsumerState<FilesHome> createState() => _FilesHomeState();
}

class _FilesHomeState extends ConsumerState<FilesHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Runs sync for the unlocked vault (push, pull, live changes).
    ref.watch(ztSyncControllerProvider);
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          VaultPage(active: _tab == 0),
          PhonePage(active: _tab == 1),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.lock_outline),
            selectedIcon: const Icon(Icons.lock),
            label: l.vault,
          ),
          NavigationDestination(
            icon: const Icon(Icons.smartphone_outlined),
            selectedIcon: const Icon(Icons.smartphone),
            label: l.phone,
          ),
        ],
      ),
    );
  }
}
