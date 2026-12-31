import 'package:flutter/material.dart';
import 'package:zero_trust_core/zero_trust_core.dart';

/// A deeper blue than ZT Time's, the colour people expect of a files app.
const Color filesAccent = Color(0xFF2563EB);

/// Files in the suite. Not in the core's `ZtSuite` list yet, so the other
/// apps don't link to it before it's released.
const ZtSuiteApp filesSuiteApp = ZtSuiteApp(
  appId: 'files',
  name: 'Files',
  tagline: "Your phone's files and an encrypted vault",
  icon: Icons.folder_outlined,
  accent: filesAccent,
  androidPackage: 'dev.sagron.zerotrustfiles',
);

/// Never change `appId`: the vault's keys are derived from it, so existing
/// vaults would no longer open.
const ZtAppConfig filesAppConfig = ZtAppConfig(
  appId: 'files',
  displayName: 'Zero-Trust Files',
  accent: filesAccent,
);
