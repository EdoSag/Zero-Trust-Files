import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_l10n_en.dart';
import 'app_l10n_he.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('he'),
  ];

  /// No description provided for @vault.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get vault;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @nameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Type a name.'**
  String get nameEmpty;

  /// No description provided for @nameSlash.
  ///
  /// In en, this message translates to:
  /// **'A name can\'t contain / or \\.'**
  String get nameSlash;

  /// No description provided for @nameDots.
  ///
  /// In en, this message translates to:
  /// **'This name can\'t be used.'**
  String get nameDots;

  /// No description provided for @nameTooLong.
  ///
  /// In en, this message translates to:
  /// **'This name is too long.'**
  String get nameTooLong;

  /// No description provided for @nameTaken.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" already exists here.'**
  String nameTaken(String name);

  /// No description provided for @newFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get newFolder;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get sortNewest;

  /// No description provided for @sortLargest.
  ///
  /// In en, this message translates to:
  /// **'Largest first'**
  String get sortLargest;

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Empty} =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @folderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get folderEmpty;

  /// No description provided for @nothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found'**
  String get nothingFound;

  /// No description provided for @noFoldersHere.
  ///
  /// In en, this message translates to:
  /// **'No folders here'**
  String get noFoldersHere;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Nothing was changed.'**
  String get somethingWentWrong;

  /// No description provided for @cantMoveIntoItself.
  ///
  /// In en, this message translates to:
  /// **'A folder can\'t be moved into itself.'**
  String get cantMoveIntoItself;

  /// No description provided for @moveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to…'**
  String get moveTo;

  /// No description provided for @copyTo.
  ///
  /// In en, this message translates to:
  /// **'Copy to…'**
  String get copyTo;

  /// No description provided for @moveHere.
  ///
  /// In en, this message translates to:
  /// **'Move here'**
  String get moveHere;

  /// No description provided for @copyHere.
  ///
  /// In en, this message translates to:
  /// **'Copy here'**
  String get copyHere;

  /// No description provided for @saveHere.
  ///
  /// In en, this message translates to:
  /// **'Save here'**
  String get saveHere;

  /// No description provided for @moving.
  ///
  /// In en, this message translates to:
  /// **'Moving…'**
  String get moving;

  /// No description provided for @copying.
  ///
  /// In en, this message translates to:
  /// **'Copying…'**
  String get copying;

  /// No description provided for @deleting.
  ///
  /// In en, this message translates to:
  /// **'Deleting…'**
  String get deleting;

  /// No description provided for @encrypting.
  ///
  /// In en, this message translates to:
  /// **'Encrypting…'**
  String get encrypting;

  /// No description provided for @decrypting.
  ///
  /// In en, this message translates to:
  /// **'Decrypting…'**
  String get decrypting;

  /// No description provided for @progressBytes.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String progressBytes(String done, String total);

  /// No description provided for @progressOf.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String progressOf(int index, int count);

  /// No description provided for @deleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteTitle(String name);

  /// No description provided for @openInAnotherApp.
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get openInAnotherApp;

  /// No description provided for @noAppToOpen.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone opens this kind of file.'**
  String get noAppToOpen;

  /// No description provided for @cantShowFile.
  ///
  /// In en, this message translates to:
  /// **'This file can\'t be shown here.'**
  String get cantShowFile;

  /// No description provided for @searchVault.
  ///
  /// In en, this message translates to:
  /// **'Search the vault'**
  String get searchVault;

  /// No description provided for @searchVaultHint.
  ///
  /// In en, this message translates to:
  /// **'Search the vault'**
  String get searchVaultHint;

  /// No description provided for @vaultEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Your vault is empty'**
  String get vaultEmptyTitle;

  /// No description provided for @vaultEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Files you add are encrypted on this phone before they\'re stored. Only you can open them.'**
  String get vaultEmptyBody;

  /// No description provided for @cantOpenVault.
  ///
  /// In en, this message translates to:
  /// **'The vault couldn\'t be opened.'**
  String get cantOpenVault;

  /// No description provided for @addToVault.
  ///
  /// In en, this message translates to:
  /// **'Add to vault'**
  String get addToVault;

  /// No description provided for @addFiles.
  ///
  /// In en, this message translates to:
  /// **'Add files'**
  String get addFiles;

  /// No description provided for @addedToVault.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file added to the vault. The original is still on your phone.} other{{count} files added to the vault. The originals are still on your phone.}}'**
  String addedToVault(int count);

  /// No description provided for @moveToVault.
  ///
  /// In en, this message translates to:
  /// **'Move to vault'**
  String get moveToVault;

  /// No description provided for @copyToVault.
  ///
  /// In en, this message translates to:
  /// **'Copy to vault'**
  String get copyToVault;

  /// No description provided for @movedToVault.
  ///
  /// In en, this message translates to:
  /// **'Moved to the vault'**
  String get movedToVault;

  /// No description provided for @copiedToVault.
  ///
  /// In en, this message translates to:
  /// **'Copied to the vault'**
  String get copiedToVault;

  /// No description provided for @deleteVaultFileBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s deleted from the vault on all your devices. This can\'t be undone.'**
  String get deleteVaultFileBody;

  /// No description provided for @deleteVaultFolderBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{The folder is deleted on all your devices.} =1{The folder and the 1 file in it are deleted on all your devices. This can\'t be undone.} other{The folder and the {count} files in it are deleted on all your devices. This can\'t be undone.}}'**
  String deleteVaultFolderBody(int count);

  /// No description provided for @openElsewhereBody.
  ///
  /// In en, this message translates to:
  /// **'A decrypted copy is handed to the other app. This app deletes its copy when the vault locks, but the other app may keep its own.'**
  String get openElsewhereBody;

  /// No description provided for @saveToPhone.
  ///
  /// In en, this message translates to:
  /// **'Save to phone'**
  String get saveToPhone;

  /// No description provided for @savedAs.
  ///
  /// In en, this message translates to:
  /// **'Saved as \"{name}\"'**
  String savedAs(String name);

  /// No description provided for @vaultHolds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Empty} =1{1 file, {size}} other{{count} files, {size}}}'**
  String vaultHolds(int count, String size);

  /// No description provided for @vaultLocked.
  ///
  /// In en, this message translates to:
  /// **'The vault is locked. Unlock it and try again.'**
  String get vaultLocked;

  /// No description provided for @fileNotOnDevice.
  ///
  /// In en, this message translates to:
  /// **'This file hasn\'t finished uploading from the device that added it.'**
  String get fileNotOnDevice;

  /// No description provided for @accountStorageFull.
  ///
  /// In en, this message translates to:
  /// **'Your account\'s storage is full, so this wasn\'t added.'**
  String get accountStorageFull;

  /// No description provided for @phoneAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Browse your phone\'s files'**
  String get phoneAccessTitle;

  /// No description provided for @phoneAccessBody.
  ///
  /// In en, this message translates to:
  /// **'To show Download, Documents and your other folders, Android asks you to turn on \"All files access\" for ZT Files. The files stay on your phone: nothing here is uploaded.'**
  String get phoneAccessBody;

  /// No description provided for @allowAccess.
  ///
  /// In en, this message translates to:
  /// **'Allow access'**
  String get allowAccess;

  /// No description provided for @phoneAccessSetting.
  ///
  /// In en, this message translates to:
  /// **'Access to phone files'**
  String get phoneAccessSetting;

  /// No description provided for @phoneAccessOn.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get phoneAccessOn;

  /// No description provided for @phoneAccessOff.
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get phoneAccessOff;

  /// No description provided for @phoneUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Phone storage isn\'t available on this device.'**
  String get phoneUnavailable;

  /// No description provided for @phoneStorageError.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s storage refused that. Nothing was changed.'**
  String get phoneStorageError;

  /// No description provided for @cantOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder can\'t be opened.'**
  String get cantOpenFolder;

  /// No description provided for @searchThisFolder.
  ///
  /// In en, this message translates to:
  /// **'Search this folder'**
  String get searchThisFolder;

  /// No description provided for @showHidden.
  ///
  /// In en, this message translates to:
  /// **'Show hidden files'**
  String get showHidden;

  /// No description provided for @deletePhoneFileBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s deleted from your phone. This can\'t be undone.'**
  String get deletePhoneFileBody;

  /// No description provided for @deletePhoneFolderBody.
  ///
  /// In en, this message translates to:
  /// **'The folder and everything in it are deleted from your phone. This can\'t be undone.'**
  String get deletePhoneFolderBody;

  /// No description provided for @extractAll.
  ///
  /// In en, this message translates to:
  /// **'Extract all'**
  String get extractAll;

  /// No description provided for @extractToPhone.
  ///
  /// In en, this message translates to:
  /// **'Extract to phone…'**
  String get extractToPhone;

  /// No description provided for @extractToVault.
  ///
  /// In en, this message translates to:
  /// **'Extract to vault…'**
  String get extractToVault;

  /// No description provided for @extractHere.
  ///
  /// In en, this message translates to:
  /// **'Extract here'**
  String get extractHere;

  /// No description provided for @extracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting…'**
  String get extracting;

  /// No description provided for @extractedTo.
  ///
  /// In en, this message translates to:
  /// **'Extracted to \"{name}\"'**
  String extractedTo(String name);

  /// No description provided for @extractedToVault.
  ///
  /// In en, this message translates to:
  /// **'Extracted into the vault, encrypted'**
  String get extractedToVault;

  /// No description provided for @lockedLeftOut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 password-protected file was left out.} other{{count} password-protected files were left out.}}'**
  String lockedLeftOut(int count);

  /// No description provided for @zipLeftOut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item isn\'t shown: its name points outside the zip, or it is a link.} other{{count} items aren\'t shown: their names point outside the zip, or they are links.}}'**
  String zipLeftOut(int count);

  /// No description provided for @zipEmpty.
  ///
  /// In en, this message translates to:
  /// **'This zip is empty'**
  String get zipEmpty;

  /// No description provided for @zipUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This zip can\'t be read. It may be damaged, or not a zip.'**
  String get zipUnreadable;

  /// No description provided for @zipTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This zip is too large to unpack here, or it is packed in a way that could fill your phone.'**
  String get zipTooLarge;

  /// No description provided for @zipItemLocked.
  ///
  /// In en, this message translates to:
  /// **'This file is password-protected inside the zip. ZT Files can\'t open those yet.'**
  String get zipItemLocked;

  /// No description provided for @compressToZip.
  ///
  /// In en, this message translates to:
  /// **'Compress to zip'**
  String get compressToZip;

  /// No description provided for @compressing.
  ///
  /// In en, this message translates to:
  /// **'Compressing…'**
  String get compressing;
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'he'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
    case 'he':
      return AppL10nHe();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
