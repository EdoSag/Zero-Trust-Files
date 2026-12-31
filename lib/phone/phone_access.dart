import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'phone_storage.dart';

/// The Android side of the phone's storage: where it is, whether the
/// person has allowed "All files access", and handing a file to another
/// app to open.
abstract class PhoneAccess {
  /// The shared storage folder, or null where there is none (not Android).
  Future<String?> root();

  Future<bool> granted();

  /// Opens Android's "All files access" screen for this app (or, before
  /// Android 11, asks for the storage permission).
  Future<void> request();

  /// Shows Android's "Open with" for the file at [path]. False when no app
  /// can open it.
  Future<bool> open(String path, {String? mimeType});
}

class ChannelPhoneAccess implements PhoneAccess {
  const ChannelPhoneAccess();

  static const _channel = MethodChannel('dev.sagron.zerotrustfiles/storage');

  @override
  Future<String?> root() async {
    try {
      return await _channel.invokeMethod<String>('root');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> granted() async {
    try {
      return await _channel.invokeMethod<bool>('granted') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> request() async {
    try {
      await _channel.invokeMethod<void>('request');
    } on MissingPluginException {
      // Not Android.
    } on PlatformException {
      // No settings screen on this device; the page keeps asking.
    }
  }

  @override
  Future<bool> open(String path, {String? mimeType}) async {
    try {
      return await _channel.invokeMethod<bool>('open', {
            'path': path,
            'mime': mimeType,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

final phoneAccessProvider = Provider<PhoneAccess>(
  (ref) => const ChannelPhoneAccess(),
);

/// Where the phone's storage is and whether it may be read.
class PhoneState {
  const PhoneState({required this.root, required this.granted});

  /// Null: this device has no shared storage the app can show.
  final String? root;
  final bool granted;

  PhoneStorage? get storage =>
      root != null && granted ? PhoneStorage(root!) : null;
}

class PhoneStateController extends AsyncNotifier<PhoneState> {
  @override
  Future<PhoneState> build() => _read();

  Future<PhoneState> _read() async {
    final access = ref.read(phoneAccessProvider);
    final root = await access.root();
    return PhoneState(
      root: root,
      granted: root != null && await access.granted(),
    );
  }

  /// Checks again, after the person comes back from Android's settings.
  Future<void> refresh() async {
    final next = await _read();
    if (ref.mounted) state = AsyncData(next);
  }

  Future<void> request() async {
    await ref.read(phoneAccessProvider).request();
    await refresh();
  }
}

final phoneStateProvider =
    AsyncNotifierProvider<PhoneStateController, PhoneState>(
      PhoneStateController.new,
    );
