// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get vault => 'Vault';

  @override
  String get phone => 'Phone';

  @override
  String get settings => 'Settings';

  @override
  String get search => 'Search';

  @override
  String get more => 'More';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get delete => 'Delete';

  @override
  String get rename => 'Rename';

  @override
  String get open => 'Open';

  @override
  String get share => 'Share';

  @override
  String get add => 'Add';

  @override
  String get loading => 'Loading…';

  @override
  String get name => 'Name';

  @override
  String get nameEmpty => 'Type a name.';

  @override
  String get nameSlash => 'A name can\'t contain / or \\.';

  @override
  String get nameDots => 'This name can\'t be used.';

  @override
  String get nameTooLong => 'This name is too long.';

  @override
  String nameTaken(String name) {
    return '\"$name\" already exists here.';
  }

  @override
  String get newFolder => 'New folder';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortName => 'Name';

  @override
  String get sortNewest => 'Newest first';

  @override
  String get sortLargest => 'Largest first';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get folderEmpty => 'This folder is empty';

  @override
  String get nothingFound => 'Nothing found';

  @override
  String get noFoldersHere => 'No folders here';

  @override
  String get somethingWentWrong => 'Something went wrong. Nothing was changed.';

  @override
  String get cantMoveIntoItself => 'A folder can\'t be moved into itself.';

  @override
  String get moveTo => 'Move to…';

  @override
  String get copyTo => 'Copy to…';

  @override
  String get moveHere => 'Move here';

  @override
  String get copyHere => 'Copy here';

  @override
  String get saveHere => 'Save here';

  @override
  String get moving => 'Moving…';

  @override
  String get copying => 'Copying…';

  @override
  String get deleting => 'Deleting…';

  @override
  String get encrypting => 'Encrypting…';

  @override
  String get decrypting => 'Decrypting…';

  @override
  String progressBytes(String done, String total) {
    return '$done of $total';
  }

  @override
  String progressOf(int index, int count) {
    return '$index of $count';
  }

  @override
  String deleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get openInAnotherApp => 'Open in another app';

  @override
  String get noAppToOpen => 'No app on this phone opens this kind of file.';

  @override
  String get cantShowFile => 'This file can\'t be shown here.';

  @override
  String get searchVault => 'Search the vault';

  @override
  String get searchVaultHint => 'Search the vault';

  @override
  String get vaultEmptyTitle => 'Your vault is empty';

  @override
  String get vaultEmptyBody =>
      'Files you add are encrypted on this phone before they\'re stored. Only you can open them.';

  @override
  String get cantOpenVault => 'The vault couldn\'t be opened.';

  @override
  String get addToVault => 'Add to vault';

  @override
  String get addFiles => 'Add files';

  @override
  String addedToVault(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count files added to the vault. The originals are still on your phone.',
      one: '1 file added to the vault. The original is still on your phone.',
    );
    return '$_temp0';
  }

  @override
  String get moveToVault => 'Move to vault';

  @override
  String get copyToVault => 'Copy to vault';

  @override
  String get movedToVault => 'Moved to the vault';

  @override
  String get copiedToVault => 'Copied to the vault';

  @override
  String get deleteVaultFileBody =>
      'It\'s deleted from the vault on all your devices. This can\'t be undone.';

  @override
  String deleteVaultFolderBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The folder and the $count files in it are deleted on all your devices. This can\'t be undone.',
      one:
          'The folder and the 1 file in it are deleted on all your devices. This can\'t be undone.',
      zero: 'The folder is deleted on all your devices.',
    );
    return '$_temp0';
  }

  @override
  String get openElsewhereBody =>
      'A decrypted copy is handed to the other app. This app deletes its copy when the vault locks, but the other app may keep its own.';

  @override
  String get saveToPhone => 'Save to phone';

  @override
  String savedAs(String name) {
    return 'Saved as \"$name\"';
  }

  @override
  String vaultHolds(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files, $size',
      one: '1 file, $size',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get vaultLocked => 'The vault is locked. Unlock it and try again.';

  @override
  String get fileNotOnDevice =>
      'This file hasn\'t finished uploading from the device that added it.';

  @override
  String get accountStorageFull =>
      'Your account\'s storage is full, so this wasn\'t added.';

  @override
  String get phoneAccessTitle => 'Browse your phone\'s files';

  @override
  String get phoneAccessBody =>
      'To show Download, Documents and your other folders, Android asks you to turn on \"All files access\" for ZT Files. The files stay on your phone: nothing here is uploaded.';

  @override
  String get allowAccess => 'Allow access';

  @override
  String get phoneAccessSetting => 'Access to phone files';

  @override
  String get phoneAccessOn => 'Allowed';

  @override
  String get phoneAccessOff => 'Not allowed';

  @override
  String get phoneUnavailable =>
      'Phone storage isn\'t available on this device.';

  @override
  String get phoneStorageError =>
      'The phone\'s storage refused that. Nothing was changed.';

  @override
  String get cantOpenFolder => 'This folder can\'t be opened.';

  @override
  String get searchThisFolder => 'Search this folder';

  @override
  String get showHidden => 'Show hidden files';

  @override
  String get deletePhoneFileBody =>
      'It\'s deleted from your phone. This can\'t be undone.';

  @override
  String get deletePhoneFolderBody =>
      'The folder and everything in it are deleted from your phone. This can\'t be undone.';

  @override
  String get extractAll => 'Extract all';

  @override
  String get extractToPhone => 'Extract to phone…';

  @override
  String get extractToVault => 'Extract to vault…';

  @override
  String get extractHere => 'Extract here';

  @override
  String get extracting => 'Extracting…';

  @override
  String extractedTo(String name) {
    return 'Extracted to \"$name\"';
  }

  @override
  String get extractedToVault => 'Extracted into the vault, encrypted';

  @override
  String lockedLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count password-protected files were left out.',
      one: '1 password-protected file was left out.',
    );
    return '$_temp0';
  }

  @override
  String zipLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items aren\'t shown: their names point outside the zip, or they are links.',
      one:
          '1 item isn\'t shown: its name points outside the zip, or it is a link.',
    );
    return '$_temp0';
  }

  @override
  String get zipEmpty => 'This zip is empty';

  @override
  String get zipUnreadable =>
      'This zip can\'t be read. It may be damaged, or not a zip.';

  @override
  String get zipTooLarge =>
      'This zip is too large to unpack here, or it is packed in a way that could fill your phone.';

  @override
  String get zipItemLocked =>
      'This file is password-protected inside the zip. ZT Files can\'t open those yet.';

  @override
  String get compressToZip => 'Compress to zip';

  @override
  String get compressing => 'Compressing…';
}
