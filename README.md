# Zero-Trust Files

The file manager of the Zero-Trust suite: the files on your phone, and an
encrypted vault for the ones that should stay private. On the phone it is
called **ZT Files**; in stores and on release pages, **Zero-Trust Files**.
Built on [Zero-Trust-Core](https://github.com/EdoSag/Zero-Trust-Core). Part
of the [Zero-Trust suite](https://zerotrust.bz).

This is an early version (0.2.0). It has been tested in code, not yet on
a phone.

## What it does

- **Vault**: folders and files that are encrypted on the phone before they
  are stored. Add files from the system's file chooser or straight from the
  Phone tab, make folders inside folders, rename, move, delete, sort (name,
  newest, largest) and search by name across the whole vault. Signed in,
  the vault syncs, still encrypted, to your other devices; with no account
  it stays on this phone.
- **Phone**: the phone's own storage (Download, Documents, DCIM and the
  rest): open folders, make folders, rename, move, copy, delete, sort,
  search the folders below, and show hidden files.
- **Into and out of the vault**: "Move to vault" encrypts a phone file and
  only then deletes the original; "Copy to vault" keeps it. "Save to phone"
  writes a decrypted copy to a folder you pick.
- **Viewer**: pictures and plain text open inside the app. Other kinds show
  their details, with "Open in another app" and "Share".
- **Zip files**: a zip opens like a folder, in both tabs. Look through its
  folders, open a picture or text inside it, and extract all of it, one
  folder or one file. A phone zip extracts to the phone or into the vault;
  a vault zip only into the vault, encrypted. "Compress to zip" in the
  Phone tab packs a file or folder into a new zip beside it.
- **Settings**: the suite's own (account, lock, recovery key, look,
  language), plus what the vault holds and the phone's file access.

Not in this version: receiving files shared from other apps, SD cards and
USB drives, thumbnails, previews for video, audio and PDF, RAR, 7z and
other archive formats, password-protected zip entries, compressing in the
vault, selecting
several files at once, moving a whole folder into the vault, shared vault
folders, a recycle bin, and opening files for ZT Gallery, Mail and the
browser. Android only for now.

## Privacy

ZT Files works without an account. When you sign in, it is zero-knowledge
like every Zero-Trust app: your data is encrypted on your device, with keys
made from your password, before anything is sent. The server stores only
ciphertext and your password itself is never sent, so neither we nor anyone
who breaks into the server can read your data. The recovery key shown at
sign-up is the only way back in if you forget the password. How the keys
work:
[Zero-Trust-Core](https://github.com/EdoSag/Zero-Trust-Core#key-hierarchy)
and [zerotrust.bz/security](https://zerotrust.bz/security/).

What that means for files, plainly:

- The server never sees a file's content, its name, its folder or its
  kind. It can see how many encrypted pieces there are and roughly how big
  each is (a file is cut into pieces of at most 16 MB).
- The Phone tab is not the vault. Files there are ordinary files on your
  phone, as other apps see them; this app never uploads them.
- Adding a file through the file chooser leaves the original where it was,
  and the app says so. "Move to vault" from the Phone tab is the way to
  keep only the encrypted copy. Deleting a file frees it for reuse but
  does not scrub the phone's storage.
- "Open in another app", "Share" and "Save to phone" hand a decrypted copy
  to something outside the vault; "Open in another app" says so first. The
  app deletes its own temporary copy when the vault locks, on sign-out and
  when it starts; the other app may keep its own.
- A zip in the vault is decrypted into the app's private cache while it
  is open, and each file extracted from it waits there only until it is
  encrypted into the vault; nothing from a vault zip is written to shared
  storage. Those copies are deleted as soon as they are done with, and
  also when the vault locks, on sign-out and when the app starts.
- "All files access" (`MANAGE_EXTERNAL_STORAGE`) is what lets a file
  manager list and change shared storage on Android 11 and later. You turn
  it on in Android's own settings screen, and the vault works without it.
  Android keeps some folders (such as `Android/data`) closed to every app;
  they show as "This folder can't be opened."

## One account, one core

Signing in is optional. The account is the one Zero-Trust account that
opens every app in the suite. Sign-in, unlock (fingerprint or face,
auto-lock), the recovery key, settings, the look, sync and languages come
from [Zero-Trust-Core](https://github.com/EdoSag/Zero-Trust-Core), so they
work the same in every app.

## Install

There is no release yet. Once there is one, the signed APK will be on this
repository's Releases page, like the other Zero-Trust apps. Every
Zero-Trust app is signed with the same key, and Android only installs an
update signed with it.

## Languages

English and Hebrew, with right-to-left layout. Choose under
Settings > Appearance > Language.

## How it is built

- Flutter on [Zero-Trust-Core](https://github.com/EdoSag/Zero-Trust-Core):
  the same account, lock, settings and look as every Zero-Trust app.
- `ZtAppConfig(appId: 'files')`. The vault is two kinds of synced item,
  `folder` and `file` (`lib/vault/vault_models.dart`), each sealed and
  signed by the core like a note or a task. A file's bytes are core
  attachments (`ZtAttachments`), cut into parts of 16 MB
  (`lib/vault/parts.dart`) because one attachment holds at most 20 MB; the
  `file` item lists its parts in order. A file whose parts don't add up to
  its size is refused, never shown as if it were whole.
- The Phone tab is plain `dart:io` under the shared-storage folder
  (`lib/phone/phone_storage.dart`); every path is checked to be inside it.
  The Android side (`MainActivity.kt`, channel
  `dev.sagron.zerotrustfiles/storage`) only says where that folder is,
  whether "All files access" is on, opens Android's screen for it, and
  shows "Open with" through a `FileProvider` that is not exported.
- Zips are read with the [archive](https://pub.dev/packages/archive)
  package (MIT), in a background isolate (`lib/archive/`). A zip's names
  are never used as paths as they come: a name that climbs out of the
  folder ("../"), starts at the top or is a link is left out ("zip slip"),
  and duplicates get " (2)" instead of overwriting. Against zip bombs, an
  entry never unpacks past the size the zip declares, one extraction
  stops at 4 GB, an entry over 16 MB may unpack to at most 200 times its
  packed size, and a zip may list at most 100,000 entries.
- Decrypted copies for other apps live in the app's private cache
  (`lib/common/temp_files.dart`) and are cleared on lock, sign-out and
  start.
- CI (`.github/workflows/android-apk.yml`) runs analyze and the tests and
  builds the APK; a push to main publishes it as a GitHub release. The
  suite's release checks are switched off there until Zero-Trust-Core
  lists `files` as a suite app (a Core change); switch them on once the
  pin moves to that Core version.
- Google Play asks for a declaration before an app may use
  `MANAGE_EXTERNAL_STORAGE`; file managers are a permitted use.
- Package `dev.sagron.zerotrustfiles`.

## Build from source

Flutter 3.47.9, the version CI pins (3.50 deprecates `material.dart` and
fails analyze).

First create a file named `.env` in the project folder. It is not committed
(CI writes its own) and it is bundled into the APK, so it holds public
client values only, never a service-role key:

```
SUPABASE_URL=https://<project>.supabase.co
SUPABASE_ANON_KEY=<publishable key>
```

Then:

```bash
flutter pub get
flutter analyze && flutter test
flutter run
```

Never add `cryptography_flutter`: it breaks the core's key derivation and
sign-in fails.

The tests need a `.env` file, which may be empty.

## Branches and releases

Work happens on `Dev`: pull requests target `Dev`, never `main`, and get a
test build. A release is one `Dev` → `main` pull request. Every push to
`main` builds a signed APK and a Google Play bundle and publishes them as a
GitHub Release named "Zero-Trust Files"
(`.github/workflows/android-apk.yml`). The workflow needs the repository
secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`, the
keystore shared by all Zero-Trust apps.

## Support and security

- Help centre: [zerotrust.bz/help](https://zerotrust.bz/help/). Questions and
  account deletion: support@zerotrust.bz.
- Security problems: please report them privately to cyber@zerotrust.bz. What
  the encryption does and doesn't protect against is on
  [zerotrust.bz/security](https://zerotrust.bz/security/).
- [Privacy policy](https://zerotrust.bz/privacy/) and
  [terms](https://zerotrust.bz/terms/).

## License

Copyright (C) 2026 Edo Sagron (https://zerotrust.bz)

Zero-Trust is open source under the [GNU Affero General Public License v3.0](LICENSE)
(AGPL-3.0-only), the same licence Signal uses.

- You may use, study, change and share the code, including in your own projects.
- If you share a changed version, or run it for other people over a network, you must
  publish your full source code under the same licence.
- This program comes with no warranty; see the licence for details.

Third-party libraries keep their own licences; the app lists them under
Settings > Open-source licences.

### Name and logo

The AGPL covers the code, not the brand. "Zero-Trust", "ZT", the app names and icons are
reserved. If you publish a fork, give it a different name and icon so nobody mistakes it
for an official Zero-Trust app.

### Servers

The official apps use the Zero-Trust servers. A fork must use its own backend (for
example its own Supabase project) and must not connect to the official servers.

### Contributing

Pull requests are welcome. By sending one you agree that your contribution is licensed
under the AGPL-3.0 and that the copyright holder may also license it under other terms,
including commercially. This keeps the project able to offer paid plans and other licences.
