import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_trust_core/zero_trust_core.dart';
import 'package:zerotrust_files/app/files_config.dart';
import 'package:zerotrust_files/common/system.dart';
import 'package:zerotrust_files/l10n/l10n.dart';
import 'package:zerotrust_files/phone/phone_access.dart';
import 'package:zerotrust_files/vault/vault_store.dart';

import 'fake_sync_backend.dart';

/// Everything Files needs to run without Supabase, a keychain or a disk:
/// an in-memory encrypted store per unlock, [server] for sync, [files] for
/// the encrypted bytes (shared between the devices of one test).
List<Override> filesTestOverrides({
  required SyncBackend server,
  required String deviceId,
  AttachmentBackend? files,
}) {
  final backend = files ?? InMemoryAttachmentBackend();
  // One device's encrypted copies, kept across lock and unlock.
  final cache = InMemoryAttachmentCache();
  return [
    ztAppConfigProvider.overrideWithValue(filesAppConfig),
    accountServiceProvider.overrideWithValue(
      AccountService(SignedOutBackend()),
    ),
    ztSyncBackendProvider.overrideWithValue(server),
    ztDeviceIdStoreProvider.overrideWithValue(
      InMemoryDeviceIdStore()..id = deviceId,
    ),
    ztPreferencesStoreProvider.overrideWithValue(InMemoryPreferencesStore()),
    ztLocalVaultProvider.overrideWithValue(
      LocalVault(
        keyStore: InMemoryLocalVaultKeyStore(),
        params: const KdfParams(iterations: 1000),
      ),
    ),
    ztLocalStoreProvider.overrideWith((ref) async {
      final appKey = ref.watch(
        vaultControllerProvider.select(
          (v) => v is VaultUnlocked ? v.appKey : null,
        ),
      );
      if (appKey == null) throw const VaultIsLocked();
      final store = await ZtLocalStore.open(appKey: appKey);
      ref.onDispose(store.close);
      return store;
    }),
    ztAttachmentsProvider.overrideWith((ref) async {
      final unlocked = ref.watch(
        vaultControllerProvider.select(
          (v) => v is VaultUnlocked ? v.appKey : null,
        ),
      );
      if (unlocked == null) throw const VaultIsLocked();
      return ZtAttachments(
        appId: 'files',
        userId: 'test-user',
        backend: backend,
        cache: cache,
      );
    }),
  ];
}

/// Nobody is signed in: the vault is this phone's own.
class SignedOutBackend implements AccountBackend {
  @override
  String? get currentUserId => null;
  @override
  String? get currentEmail => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// One install of the app: its own in-memory store and device id, on a
/// shared fake server, unlocked with the same account key.
class Device {
  Device(
    String id,
    FakeSyncBackend server, {
    AttachmentBackend? files,
    int partBytes = 8,
    List<Override> overrides = const [],
  }) {
    container = ProviderContainer(
      overrides: [
        ...filesTestOverrides(server: server, deviceId: id, files: files),
        // Tiny parts, so a few bytes already make a file of several.
        vaultRepositoryProvider.overrideWith(
          (ref) => VaultRepository(ref, partBytes: partBytes),
        ),
        ...overrides,
      ],
    );
  }

  late final ProviderContainer container;

  Future<void> unlock({int seed = 0}) async {
    // As the home screen does: keep sync running.
    container.listen(ztSyncControllerProvider, (_, _) {});
    await container
        .read(vaultControllerProvider.notifier)
        .unlock(Uint8List.fromList(List.generate(32, (i) => (i + seed) % 256)));
    await container.read(ztLocalStoreProvider.future);
    await container.read(ztSyncEngineProvider.future);
  }

  VaultRepository get repo => container.read(vaultRepositoryProvider);

  Future<void> sync() =>
      container.read(ztSyncControllerProvider.notifier).syncNow();
}

/// The phone's storage as a test sets it up.
class FakePhoneAccess implements PhoneAccess {
  FakePhoneAccess({this.storageRoot, this.allowed = false});

  String? storageRoot;
  bool allowed;

  /// What [request] does: by default the person allows access.
  void Function(FakePhoneAccess access) onRequest = (a) => a.allowed = true;
  final opened = <String>[];
  bool canOpen = true;

  @override
  Future<String?> root() async => storageRoot;

  @override
  Future<bool> granted() async => allowed;

  @override
  Future<void> request() async => onRequest(this);

  @override
  Future<bool> open(String path, {String? mimeType}) async {
    opened.add(path);
    return canOpen;
  }
}

/// A file chooser that hands back [files] and counts its clean-ups.
class FakeFileChooser implements FileChooser {
  FakeFileChooser([this.files = const []]);

  List<PickedFile> files;
  int cleared = 0;

  @override
  Future<List<PickedFile>> pick() async => files;

  @override
  Future<void> clear() async => cleared++;
}

PickedFile picked(String name, List<int> bytes) =>
    (name: name, open: () => Stream.value(bytes));

/// [home] in the app's own theme and languages.
Widget filesApp(Widget home, {Locale? locale}) => MaterialApp(
  theme: ZtTheme.light(accent: ZtTheme.accentFor(filesAppConfig)),
  locale: locale,
  supportedLocales: ZtLanguages.supported,
  localizationsDelegates: const [AppL10n.delegate, ...ZtLanguages.delegates],
  home: home,
);

/// A 1080x2400 phone, like the devices the app ships to.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// Lets real work (the encrypted store, files on disk) finish and the
/// screen catch up, until [found] shows or the tries run out.
Future<void> pumpUntil(
  WidgetTester tester,
  Finder found, {
  int tries = 100,
}) async {
  for (var i = 0; i < tries && found.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The same, a fixed number of rounds, for when nothing new is to appear.
Future<void> pumpRounds(WidgetTester tester, [int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// An unlocked install for a screen test, with the system's file chooser,
/// share sheet and phone storage replaced by what the test hands in.
Future<Device> openDevice(
  WidgetTester tester, {
  FakeSyncBackend? server,
  FakePhoneAccess? phone,
  FakeFileChooser? chooser,
  List<List<String>>? shared,
  String id = 'phone',
}) async {
  final device = Device(
    id,
    server ?? FakeSyncBackend(),
    overrides: [
      phoneAccessProvider.overrideWithValue(phone ?? FakePhoneAccess()),
      fileChooserProvider.overrideWithValue(chooser ?? FakeFileChooser()),
      shareFilesProvider.overrideWithValue((paths) async => shared?.add(paths)),
    ],
  );
  await tester.runAsync(device.unlock);
  return device;
}

/// [home] on [device], as the unlocked app shows it.
Future<void> showOn(
  WidgetTester tester,
  Device device,
  Widget home, {
  Locale? locale,
  bool tall = false,
}) async {
  usePhoneScreen(tester);
  // A long page (settings) all at once, with nothing left to scroll to.
  if (tall) tester.view.physicalSize = const Size(1080, 9000);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: device.container,
      child: filesApp(home, locale: locale),
    ),
  );
  await pumpRounds(tester, 5);
}

/// Taps [target] and lets what it opens (a sheet, a dialog) come in.
Future<void> tapAndWait(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await pumpRounds(tester, 8);
}

/// Real work in a test body (adding to the vault, reading a file back),
/// with the screen kept running meanwhile: some of it waits on timers
/// that only move when the test pumps.
Future<T> work<T>(WidgetTester tester, Future<T> Function() run) async {
  late T result;
  Object? error;
  StackTrace? stack;
  var done = false;
  unawaited(
    run().then(
      (value) {
        result = value;
        done = true;
      },
      onError: (Object e, StackTrace s) {
        error = e;
        stack = s;
        done = true;
      },
    ),
  );
  for (var i = 0; i < 300 && !done; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  if (error != null) Error.throwWithStackTrace(error!, stack!);
  if (!done) fail('The work did not finish.');
  return result;
}

/// Ends a screen test: unmounts, closes the store and lets snack bars,
/// sync's own timers and Riverpod's retries run out.
Future<void> finish(WidgetTester tester, Device device) async {
  await tester.pumpWidget(const SizedBox());
  device.container.dispose();
  await tester.pump(const Duration(seconds: 10));
}
