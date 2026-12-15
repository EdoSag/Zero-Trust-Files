import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../common/temp_files.dart';
import '../ui/files_home.dart';
import 'email_links.dart';

/// The shared account gate ([ZtAccountGate]) around Files.
///
/// With an account: sign in, unlock with the password or biometrics,
/// recovery key first; the vault syncs, encrypted, between devices.
/// Without one ("Use without an account"): the vault stays on this phone
/// under a key made on the phone, and unlocks with the phone's screen lock
/// or the app passcode. Signing in later offers to move it into the
/// account.
class AppGate extends ConsumerStatefulWidget {
  const AppGate({super.key});

  @override
  ConsumerState<AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<AppGate> {
  @override
  void initState() {
    super.initState();
    // Decrypted copies handed to other apps in an earlier run.
    ref.read(tempFilesProvider).clear().ignore();
  }

  @override
  Widget build(BuildContext context) {
    // The vault locked: no decrypted copy of anything in it stays behind.
    ref.listen(vaultControllerProvider.select((s) => s is VaultUnlocked), (
      was,
      now,
    ) {
      if (was == true && !now) ref.read(tempFilesProvider).clear().ignore();
    });
    return ZtAccountGate(
      emailRedirectTo: EmailLinks.confirmed,
      passwordResetRedirectTo: EmailLinks.passwordReset,
      onSignedOut: () => ref.read(tempFilesProvider).clear().ignore(),
      home: (_) => const FilesHome(),
    );
  }
}
