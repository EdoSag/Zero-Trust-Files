import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

import 'app/app_gate.dart';
import 'app/files_config.dart';
import 'l10n/l10n.dart';

/// The core's start: `.env`, the language picked in Settings (so the first
/// frame is already in it), the account server, then the links in account
/// emails before the first screen.
Future<void> main() => ztRunApp(
      config: filesAppConfig,
      beforeStart: () => dotenv.load(fileName: '.env'),
      server: () => ZtServer.fromEnv(dotenv.env),
      app: const ZeroTrustFilesApp(),
    );

class ZeroTrustFilesApp extends StatelessWidget {
  const ZeroTrustFilesApp({super.key, this.home = const AppGate()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    // Theme, language, the sign-in hand-off around [home], and any touch on
    // any screen counting as activity for auto-lock.
    return ZtAppFrame(
      // On-device task switcher label; the store name is Zero-Trust Files.
      title: 'ZT Files',
      localizationsDelegates: const [AppL10n.delegate],
      home: home,
    );
  }
}
