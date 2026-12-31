import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import '../common/temp_files.dart';
import '../ui/files_home.dart';
import 'files_config.dart';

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
    // Plain copies left by an earlier run: files handed to other apps, and
    // an import that Android stopped halfway.
    ref.read(clearPlainCopiesProvider)().ignore();
  }

  @override
  Widget build(BuildContext context) {
    // The vault locked: no plain copy of anything in it stays behind.
    ref.listen(vaultControllerProvider.select((s) => s is VaultUnlocked), (
      was,
      now,
    ) {
      if (was == true && !now) ref.read(clearPlainCopiesProvider)().ignore();
    });
    return ZtAccountGate(
      emailRedirectTo: ZtEmailLinks.confirmed,
      // https://zerotrust.bz/auth/files/ (the App Links address).
      passwordResetRedirectTo: ZtEmailLinks.passwordResetFor(
        filesAppConfig.appId,
      ),
      onSignedOut: () => ref.read(clearPlainCopiesProvider)().ignore(),
      home: (_) => const FilesHome(),
    );
  }
}
