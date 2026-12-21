import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_bn.dart';
import 'app_localizations_cs.dart';
import 'app_localizations_da.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fi.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_he.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_id.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_ms.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ro.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_sv.dart';
import 'app_localizations_th.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_uk.dart';
import 'app_localizations_vi.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('bn'),
    Locale('cs'),
    Locale('da'),
    Locale('de'),
    Locale('el'),
    Locale('en'),
    Locale('es'),
    Locale('es', '419'),
    Locale('fi'),
    Locale('fr'),
    Locale('he'),
    Locale('hi'),
    Locale('id'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('ms'),
    Locale('nl'),
    Locale('pl'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('pt', 'PT'),
    Locale('ro'),
    Locale('ru'),
    Locale('sv'),
    Locale('th'),
    Locale('tr'),
    Locale('uk'),
    Locale('vi'),
    Locale('zh'),
    Locale('zh', 'TW')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Fox List'**
  String get appTitle;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search...'**
  String get search;

  /// No description provided for @searchNotes.
  ///
  /// In en, this message translates to:
  /// **'Search notes'**
  String get searchNotes;

  /// No description provided for @addNote.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get addNote;

  /// No description provided for @folderFilter.
  ///
  /// In en, this message translates to:
  /// **'Folder filter'**
  String get folderFilter;

  /// No description provided for @noNotesYet.
  ///
  /// In en, this message translates to:
  /// **'No notes yet...'**
  String get noNotesYet;

  /// No description provided for @noNotesMatchSearch.
  ///
  /// In en, this message translates to:
  /// **'No notes match your search.'**
  String get noNotesMatchSearch;

  /// No description provided for @selectNoteToEdit.
  ///
  /// In en, this message translates to:
  /// **'Select a note to edit'**
  String get selectNoteToEdit;

  /// No description provided for @noteNotFound.
  ///
  /// In en, this message translates to:
  /// **'Note not found'**
  String get noteNotFound;

  /// No description provided for @reminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminder;

  /// No description provided for @setReminder.
  ///
  /// In en, this message translates to:
  /// **'Set reminder'**
  String get setReminder;

  /// No description provided for @editReminder.
  ///
  /// In en, this message translates to:
  /// **'Edit reminder'**
  String get editReminder;

  /// No description provided for @clearReminder.
  ///
  /// In en, this message translates to:
  /// **'Clear reminder'**
  String get clearReminder;

  /// No description provided for @reminderDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get reminderDate;

  /// No description provided for @reminderTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get reminderTime;

  /// No description provided for @reminderInPast.
  ///
  /// In en, this message translates to:
  /// **'Choose a time in the future.'**
  String get reminderInPast;

  /// No description provided for @reminderSet.
  ///
  /// In en, this message translates to:
  /// **'Reminder set'**
  String get reminderSet;

  /// No description provided for @reminderCleared.
  ///
  /// In en, this message translates to:
  /// **'Reminder cleared'**
  String get reminderCleared;

  /// No description provided for @reminderAt.
  ///
  /// In en, this message translates to:
  /// **'Reminder: {date}'**
  String reminderAt(String date);

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @notificationsOn.
  ///
  /// In en, this message translates to:
  /// **'Notifications are on'**
  String get notificationsOn;

  /// No description provided for @notificationsOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off'**
  String get notificationsOff;

  /// No description provided for @notificationsOffExplanation.
  ///
  /// In en, this message translates to:
  /// **'Reminders are saved but will not appear until you allow notifications in system settings.'**
  String get notificationsOffExplanation;

  /// No description provided for @notificationSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notificationSettings;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @exactAlarmsOff.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms are off'**
  String get exactAlarmsOff;

  /// No description provided for @exactAlarmsExplanation.
  ///
  /// In en, this message translates to:
  /// **'Reminders may arrive a few minutes late until you allow exact alarms in system settings.'**
  String get exactAlarmsExplanation;

  /// No description provided for @exactAlarmSettings.
  ///
  /// In en, this message translates to:
  /// **'Allow exact alarms'**
  String get exactAlarmSettings;

  /// No description provided for @remindersUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Reminders are not available on this device.'**
  String get remindersUnsupported;

  /// No description provided for @remindersUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not read reminder settings'**
  String get remindersUnavailable;

  /// No description provided for @folders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get folders;

  /// No description provided for @viewOptions.
  ///
  /// In en, this message translates to:
  /// **'View options'**
  String get viewOptions;

  /// No description provided for @toggleTheme.
  ///
  /// In en, this message translates to:
  /// **'Toggle theme'**
  String get toggleTheme;

  /// No description provided for @clearFolderFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear folder filter'**
  String get clearFolderFilter;

  /// No description provided for @unfiled.
  ///
  /// In en, this message translates to:
  /// **'Unfiled'**
  String get unfiled;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @allNotes.
  ///
  /// In en, this message translates to:
  /// **'All Notes'**
  String get allNotes;

  /// No description provided for @newFolderName.
  ///
  /// In en, this message translates to:
  /// **'New folder name...'**
  String get newFolderName;

  /// No description provided for @renameFolder.
  ///
  /// In en, this message translates to:
  /// **'Rename Folder'**
  String get renameFolder;

  /// No description provided for @folderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get folderName;

  /// No description provided for @deleteFolder.
  ///
  /// In en, this message translates to:
  /// **'Delete Folder?'**
  String get deleteFolder;

  /// No description provided for @deleteFolderMessage.
  ///
  /// In en, this message translates to:
  /// **'Notes in this folder will not be deleted, they will become unfiled.'**
  String get deleteFolderMessage;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @whatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNew;

  /// No description provided for @deleteNote.
  ///
  /// In en, this message translates to:
  /// **'Delete Note?'**
  String get deleteNote;

  /// No description provided for @deleteNoteMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this note?'**
  String get deleteNoteMessage;

  /// No description provided for @noteDeleted.
  ///
  /// In en, this message translates to:
  /// **'Note deleted'**
  String get noteDeleted;

  /// No description provided for @folderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Folder deleted'**
  String get folderDeleted;

  /// No description provided for @errorDeletingFolder.
  ///
  /// In en, this message translates to:
  /// **'Error deleting folder: {error}'**
  String errorDeletingFolder(String error);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @noteMoved.
  ///
  /// In en, this message translates to:
  /// **'Note moved'**
  String get noteMoved;

  /// No description provided for @subfolder.
  ///
  /// In en, this message translates to:
  /// **'Subfolder'**
  String get subfolder;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @noteTitle.
  ///
  /// In en, this message translates to:
  /// **'Note Title...'**
  String get noteTitle;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @folder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folder;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @noteColour.
  ///
  /// In en, this message translates to:
  /// **'Note Colour'**
  String get noteColour;

  /// No description provided for @hideFormattingToolbar.
  ///
  /// In en, this message translates to:
  /// **'Hide formatting toolbar'**
  String get hideFormattingToolbar;

  /// No description provided for @showFormattingToolbar.
  ///
  /// In en, this message translates to:
  /// **'Show formatting toolbar'**
  String get showFormattingToolbar;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// No description provided for @startTyping.
  ///
  /// In en, this message translates to:
  /// **'Start typing...'**
  String get startTyping;

  /// No description provided for @manageTags.
  ///
  /// In en, this message translates to:
  /// **'Manage Tags'**
  String get manageTags;

  /// No description provided for @newTag.
  ///
  /// In en, this message translates to:
  /// **'New tag...'**
  String get newTag;

  /// No description provided for @moveToFolder.
  ///
  /// In en, this message translates to:
  /// **'Move to Folder'**
  String get moveToFolder;

  /// No description provided for @noFolder.
  ///
  /// In en, this message translates to:
  /// **'No Folder'**
  String get noFolder;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @noteCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Note cannot be empty'**
  String get noteCannotBeEmpty;

  /// No description provided for @brokenNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'This note could not be opened'**
  String get brokenNoteTitle;

  /// No description provided for @brokenNoteMessage.
  ///
  /// In en, this message translates to:
  /// **'The saved content is not valid rich text. It is shown exactly as stored below and Fox List will not overwrite it.'**
  String get brokenNoteMessage;

  /// No description provided for @copyRawContent.
  ///
  /// In en, this message translates to:
  /// **'Copy raw content'**
  String get copyRawContent;

  /// No description provided for @rawContentCopied.
  ///
  /// In en, this message translates to:
  /// **'Raw content copied'**
  String get rawContentCopied;

  /// No description provided for @repairNotes.
  ///
  /// In en, this message translates to:
  /// **'Repair notes'**
  String get repairNotes;

  /// No description provided for @repairNotesMessage.
  ///
  /// In en, this message translates to:
  /// **'These notes contain content Fox List cannot read. Copy the raw data out before deleting them.'**
  String get repairNotesMessage;

  /// No description provided for @noBrokenNotes.
  ///
  /// In en, this message translates to:
  /// **'No notes need repair'**
  String get noBrokenNotes;

  /// No description provided for @savingTitleOnly.
  ///
  /// In en, this message translates to:
  /// **'Saving note with title only'**
  String get savingTitleOnly;

  /// No description provided for @linkAddLabel.
  ///
  /// In en, this message translates to:
  /// **'Add link'**
  String get linkAddLabel;

  /// No description provided for @linkEditLabel.
  ///
  /// In en, this message translates to:
  /// **'Edit link'**
  String get linkEditLabel;

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid URL'**
  String get invalidUrl;

  /// No description provided for @openLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLinkTitle;

  /// No description provided for @openLinkAction.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openLinkAction;

  /// No description provided for @openLinkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Open this link?\n\n{url}'**
  String openLinkConfirm(String url);

  /// No description provided for @errorOpeningLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open link: {error}'**
  String errorOpeningLink(String error);

  /// No description provided for @linkTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add or edit link'**
  String get linkTooltip;

  /// No description provided for @linkApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get linkApply;

  /// No description provided for @removeLink.
  ///
  /// In en, this message translates to:
  /// **'Remove link'**
  String get removeLink;

  /// No description provided for @linkUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device cannot open that link.'**
  String get linkUnavailable;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @errorSavingNote.
  ///
  /// In en, this message translates to:
  /// **'Error saving note: {error}'**
  String errorSavingNote(String error);

  /// No description provided for @errorSavingSettings.
  ///
  /// In en, this message translates to:
  /// **'Could not save settings: {error}'**
  String errorSavingSettings(String error);

  /// No description provided for @errorDeletingNote.
  ///
  /// In en, this message translates to:
  /// **'Error deleting note: {error}'**
  String errorDeletingNote(String error);

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort By'**
  String get sortBy;

  /// No description provided for @sortForFolder.
  ///
  /// In en, this message translates to:
  /// **'Sort by ({folder})'**
  String sortForFolder(String folder);

  /// No description provided for @dateNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Date (Newest First)'**
  String get dateNewestFirst;

  /// No description provided for @dateOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Date (Oldest First)'**
  String get dateOldestFirst;

  /// No description provided for @titleAZ.
  ///
  /// In en, this message translates to:
  /// **'Title (A-Z)'**
  String get titleAZ;

  /// No description provided for @titleZA.
  ///
  /// In en, this message translates to:
  /// **'Title (Z-A)'**
  String get titleZA;

  /// No description provided for @showTags.
  ///
  /// In en, this message translates to:
  /// **'Show Tags'**
  String get showTags;

  /// No description provided for @showTagFilter.
  ///
  /// In en, this message translates to:
  /// **'Show Tag Filter'**
  String get showTagFilter;

  /// No description provided for @showNotePreviews.
  ///
  /// In en, this message translates to:
  /// **'Show Note Previews'**
  String get showNotePreviews;

  /// No description provided for @alternatingRowColors.
  ///
  /// In en, this message translates to:
  /// **'Alternating Row Colors'**
  String get alternatingRowColors;

  /// No description provided for @animateAddButton.
  ///
  /// In en, this message translates to:
  /// **'Animate Add Button'**
  String get animateAddButton;

  /// No description provided for @checklistProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String checklistProgress(int done, int total);

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'(Untitled)'**
  String get untitled;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @accentColor.
  ///
  /// In en, this message translates to:
  /// **'Theme Color'**
  String get accentColor;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get systemDefault;

  /// No description provided for @emptyNoteDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Empty note discarded'**
  String get emptyNoteDiscarded;

  /// No description provided for @folderAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'A folder with this name already exists'**
  String get folderAlreadyExists;

  /// No description provided for @tagAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'A tag with this name already exists'**
  String get tagAlreadyExists;

  /// No description provided for @searchLanguages.
  ///
  /// In en, this message translates to:
  /// **'Search languages'**
  String get searchLanguages;

  /// No description provided for @tooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long: maximum {count} characters'**
  String tooLong(int count);

  /// No description provided for @renameTag.
  ///
  /// In en, this message translates to:
  /// **'Rename tag'**
  String get renameTag;

  /// No description provided for @tagName.
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get tagName;

  /// No description provided for @deleteTag.
  ///
  /// In en, this message translates to:
  /// **'Delete tag?'**
  String get deleteTag;

  /// No description provided for @deleteTagMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes the tag from every note. The notes themselves are kept.'**
  String get deleteTagMessage;

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get noTags;

  /// No description provided for @tagNoteCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String tagNoteCount(int count);

  /// No description provided for @tagRenamed.
  ///
  /// In en, this message translates to:
  /// **'Tag renamed to {tag}'**
  String tagRenamed(String tag);

  /// No description provided for @tagFilter.
  ///
  /// In en, this message translates to:
  /// **'Tag filter'**
  String get tagFilter;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your changes. Please try again.'**
  String get saveFailed;

  /// No description provided for @startupError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong starting Fox List.\n\nPlease try clearing app data or reinstalling.\n\nError: {error}'**
  String startupError(String error);

  /// No description provided for @copyBackup.
  ///
  /// In en, this message translates to:
  /// **'Copy backup to clipboard'**
  String get copyBackup;

  /// No description provided for @backupCopied.
  ///
  /// In en, this message translates to:
  /// **'Backup copied to the clipboard'**
  String get backupCopied;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not create a backup: {error}'**
  String backupFailed(String error);

  /// No description provided for @searchScopeAll.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get searchScopeAll;

  /// No description provided for @searchScopeFolder.
  ///
  /// In en, this message translates to:
  /// **'This folder'**
  String get searchScopeFolder;

  /// No description provided for @filterPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get filterPinned;

  /// No description provided for @filterTag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get filterTag;

  /// No description provided for @filterColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get filterColor;

  /// No description provided for @filterDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get filterDateRange;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @searchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No results} =1{1 result} other{{count} results}}'**
  String searchResultCount(int count);

  /// No description provided for @insertImage.
  ///
  /// In en, this message translates to:
  /// **'Insert image'**
  String get insertImage;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get imageUnavailable;

  /// No description provided for @imageInsertFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add the image'**
  String get imageInsertFailed;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @addFolder.
  ///
  /// In en, this message translates to:
  /// **'Add folder'**
  String get addFolder;

  /// No description provided for @folderActions.
  ///
  /// In en, this message translates to:
  /// **'Folder actions'**
  String get folderActions;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @folderAppearance.
  ///
  /// In en, this message translates to:
  /// **'Folder icon and colour'**
  String get folderAppearance;

  /// No description provided for @folderIcon.
  ///
  /// In en, this message translates to:
  /// **'Icon'**
  String get folderIcon;

  /// No description provided for @folderColour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get folderColour;

  /// No description provided for @noIcon.
  ///
  /// In en, this message translates to:
  /// **'No icon'**
  String get noIcon;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @noColour.
  ///
  /// In en, this message translates to:
  /// **'No colour'**
  String get noColour;

  /// No description provided for @folderColourTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get folderColourTeal;

  /// No description provided for @folderIconWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get folderIconWork;

  /// No description provided for @folderIconHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get folderIconHome;

  /// No description provided for @folderIconStar.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get folderIconStar;

  /// No description provided for @folderIconBook.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get folderIconBook;

  /// No description provided for @folderIconIdea.
  ///
  /// In en, this message translates to:
  /// **'Idea'**
  String get folderIconIdea;

  /// No description provided for @folderIconShopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get folderIconShopping;

  /// No description provided for @folderIconSchool.
  ///
  /// In en, this message translates to:
  /// **'School'**
  String get folderIconSchool;

  /// No description provided for @folderIconHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart'**
  String get folderIconHeart;

  /// No description provided for @folderIconTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get folderIconTravel;

  /// No description provided for @saveNote.
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get saveNote;

  /// No description provided for @moreFormatting.
  ///
  /// In en, this message translates to:
  /// **'More formatting'**
  String get moreFormatting;

  /// No description provided for @noteColourRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get noteColourRed;

  /// No description provided for @noteColourDeepOrange.
  ///
  /// In en, this message translates to:
  /// **'Deep orange'**
  String get noteColourDeepOrange;

  /// No description provided for @noteColourAmber.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get noteColourAmber;

  /// No description provided for @noteColourGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get noteColourGreen;

  /// No description provided for @noteColourBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get noteColourBlue;

  /// No description provided for @noteColourPurple.
  ///
  /// In en, this message translates to:
  /// **'Purple'**
  String get noteColourPurple;

  /// No description provided for @noteColourBrown.
  ///
  /// In en, this message translates to:
  /// **'Brown'**
  String get noteColourBrown;

  /// No description provided for @noteColourBlueGrey.
  ///
  /// In en, this message translates to:
  /// **'Blue grey'**
  String get noteColourBlueGrey;

  /// No description provided for @accentColourSageGreen.
  ///
  /// In en, this message translates to:
  /// **'Sage green'**
  String get accentColourSageGreen;

  /// No description provided for @accentColourSteelBlue.
  ///
  /// In en, this message translates to:
  /// **'Steel blue'**
  String get accentColourSteelBlue;

  /// No description provided for @accentColourTerracotta.
  ///
  /// In en, this message translates to:
  /// **'Terracotta'**
  String get accentColourTerracotta;

  /// No description provided for @accentColourPlum.
  ///
  /// In en, this message translates to:
  /// **'Plum'**
  String get accentColourPlum;

  /// No description provided for @accentColourCrimson.
  ///
  /// In en, this message translates to:
  /// **'Crimson'**
  String get accentColourCrimson;

  /// No description provided for @accentColourTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get accentColourTeal;

  /// No description provided for @accentColourAmberGold.
  ///
  /// In en, this message translates to:
  /// **'Amber gold'**
  String get accentColourAmberGold;

  /// No description provided for @accentColourSlate.
  ///
  /// In en, this message translates to:
  /// **'Slate'**
  String get accentColourSlate;

  /// No description provided for @accentColourRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get accentColourRose;

  /// No description provided for @accentColourIndigo.
  ///
  /// In en, this message translates to:
  /// **'Indigo'**
  String get accentColourIndigo;

  /// No description provided for @dataSection.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataSection;

  /// No description provided for @exportNotes.
  ///
  /// In en, this message translates to:
  /// **'Export all notes'**
  String get exportNotes;

  /// No description provided for @exportNotesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Zip with a JSON backup and Markdown files'**
  String get exportNotesSubtitle;

  /// No description provided for @exportInProgress.
  ///
  /// In en, this message translates to:
  /// **'Exporting notes...'**
  String get exportInProgress;

  /// No description provided for @exportComplete.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Exported 1 note} other{Exported {count} notes}}'**
  String exportComplete(int count);

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @exportShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Export saved in the exports folder, but sharing failed: {error}. A new export replaces this file.'**
  String exportShareFailed(String error);

  /// No description provided for @importBackup.
  ///
  /// In en, this message translates to:
  /// **'Import a Fox List backup'**
  String get importBackup;

  /// No description provided for @importBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Merge notes from a Fox List backup, plain or encrypted'**
  String get importBackupSubtitle;

  /// No description provided for @importInProgress.
  ///
  /// In en, this message translates to:
  /// **'Importing notes...'**
  String get importInProgress;

  /// No description provided for @importComplete.
  ///
  /// In en, this message translates to:
  /// **'{added} added, {updated} updated, {skipped} skipped'**
  String importComplete(int added, int updated, int skipped);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// No description provided for @encryptExport.
  ///
  /// In en, this message translates to:
  /// **'Encrypt export'**
  String get encryptExport;

  /// No description provided for @encryptExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require a passphrase to open the backup'**
  String get encryptExportSubtitle;

  /// No description provided for @openEncryptedBackup.
  ///
  /// In en, this message translates to:
  /// **'Open encrypted backup'**
  String get openEncryptedBackup;

  /// No description provided for @passphrase.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get passphrase;

  /// No description provided for @confirmPassphrase.
  ///
  /// In en, this message translates to:
  /// **'Confirm passphrase'**
  String get confirmPassphrase;

  /// No description provided for @passphraseRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a passphrase'**
  String get passphraseRequired;

  /// No description provided for @passphraseTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters'**
  String get passphraseTooShort;

  /// No description provided for @passphraseMismatch.
  ///
  /// In en, this message translates to:
  /// **'The passphrases do not match'**
  String get passphraseMismatch;

  /// No description provided for @passphraseNoRecovery.
  ///
  /// In en, this message translates to:
  /// **'There is no recovery. If you lose this passphrase, this backup cannot be opened, by you or by anyone.'**
  String get passphraseNoRecovery;

  /// No description provided for @storageUsed.
  ///
  /// In en, this message translates to:
  /// **'Storage used'**
  String get storageUsed;

  /// No description provided for @storageUsageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get storageUsageUnavailable;

  /// No description provided for @attachmentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No attachments} =1{1 attachment} other{{count} attachments}}'**
  String attachmentCount(int count);

  /// No description provided for @noNotesMatchFilters.
  ///
  /// In en, this message translates to:
  /// **'No notes match the filters.'**
  String get noNotesMatchFilters;

  /// No description provided for @dateRangeValue.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String dateRangeValue(String start, String end);

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutTagline.
  ///
  /// In en, this message translates to:
  /// **'A simple, local-first notes app.'**
  String get aboutTagline;

  /// No description provided for @versionBuild.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String versionBuild(String version, String build);

  /// No description provided for @openSourceLine.
  ///
  /// In en, this message translates to:
  /// **'Fox List is free and open source.'**
  String get openSourceLine;

  /// No description provided for @repository.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get repository;

  /// No description provided for @github.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get github;

  /// No description provided for @licence.
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get licence;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyStatement.
  ///
  /// In en, this message translates to:
  /// **'Everything stays on this device. No accounts, no analytics, no network requests.'**
  String get privacyStatement;

  /// No description provided for @madeBy.
  ///
  /// In en, this message translates to:
  /// **'Made by {team}'**
  String madeBy(String team);

  /// No description provided for @openSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open source licences'**
  String get openSourceLicences;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @linkCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the link'**
  String get linkCopyFailed;

  /// No description provided for @googlePlay.
  ///
  /// In en, this message translates to:
  /// **'Google Play'**
  String get googlePlay;

  /// No description provided for @appStore.
  ///
  /// In en, this message translates to:
  /// **'App Store'**
  String get appStore;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link'**
  String get linkOpenFailed;

  /// No description provided for @versionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Version unavailable'**
  String get versionUnknown;

  /// No description provided for @shareNote.
  ///
  /// In en, this message translates to:
  /// **'Share note'**
  String get shareNote;

  /// No description provided for @addToExistingNote.
  ///
  /// In en, this message translates to:
  /// **'Add to existing note'**
  String get addToExistingNote;

  /// No description provided for @shareAsMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Markdown (.md)'**
  String get shareAsMarkdown;

  /// No description provided for @shareAsPlainText.
  ///
  /// In en, this message translates to:
  /// **'Plain text (.txt)'**
  String get shareAsPlainText;

  /// No description provided for @shareAsHtml.
  ///
  /// In en, this message translates to:
  /// **'HTML (.html)'**
  String get shareAsHtml;

  /// No description provided for @errorSharingNote.
  ///
  /// In en, this message translates to:
  /// **'Could not share note: {error}'**
  String errorSharingNote(String error);

  /// No description provided for @trash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get trash;

  /// No description provided for @trashEmpty.
  ///
  /// In en, this message translates to:
  /// **'Trash is empty'**
  String get trashEmpty;

  /// No description provided for @trashRetentionInfo.
  ///
  /// In en, this message translates to:
  /// **'Notes in the trash are deleted forever after 30 days.'**
  String get trashRetentionInfo;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @deleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete forever'**
  String get deleteForever;

  /// No description provided for @deleteForeverConfirm.
  ///
  /// In en, this message translates to:
  /// **'This note will be deleted permanently. This cannot be undone.'**
  String get deleteForeverConfirm;

  /// No description provided for @emptyTrash.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get emptyTrash;

  /// No description provided for @emptyTrashConfirm.
  ///
  /// In en, this message translates to:
  /// **'All notes in the trash will be deleted permanently. This cannot be undone.'**
  String get emptyTrashConfirm;

  /// No description provided for @errorRestoringNote.
  ///
  /// In en, this message translates to:
  /// **'Error restoring note: {error}'**
  String errorRestoringNote(String error);

  /// No description provided for @errorDeletingForever.
  ///
  /// In en, this message translates to:
  /// **'Error deleting note: {error}'**
  String errorDeletingForever(String error);

  /// No description provided for @errorEmptyingTrash.
  ///
  /// In en, this message translates to:
  /// **'Error emptying trash: {error}'**
  String errorEmptyingTrash(String error);

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive;

  /// No description provided for @archivedNotes.
  ///
  /// In en, this message translates to:
  /// **'Archived notes'**
  String get archivedNotes;

  /// No description provided for @allNotesArchived.
  ///
  /// In en, this message translates to:
  /// **'All notes are archived'**
  String get allNotesArchived;

  /// No description provided for @viewArchive.
  ///
  /// In en, this message translates to:
  /// **'View archive'**
  String get viewArchive;

  /// No description provided for @archiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived notes'**
  String get archiveEmpty;

  /// No description provided for @archiveHelp.
  ///
  /// In en, this message translates to:
  /// **'About archived notes'**
  String get archiveHelp;

  /// No description provided for @archiveHelpMessage.
  ///
  /// In en, this message translates to:
  /// **'Archived notes are hidden from the main list and search, but they stay on this device. Tap the restore button on a note to put it back in your list.'**
  String get archiveHelpMessage;

  /// No description provided for @noteArchived.
  ///
  /// In en, this message translates to:
  /// **'Note archived'**
  String get noteArchived;

  /// No description provided for @includeArchivedNotes.
  ///
  /// In en, this message translates to:
  /// **'Show archived notes in the list and search'**
  String get includeArchivedNotes;

  /// No description provided for @errorArchivingNote.
  ///
  /// In en, this message translates to:
  /// **'Could not archive note: {error}'**
  String errorArchivingNote(String error);

  /// No description provided for @errorUnarchivingNote.
  ///
  /// In en, this message translates to:
  /// **'Could not restore archived note: {error}'**
  String errorUnarchivingNote(String error);

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @listDensity.
  ///
  /// In en, this message translates to:
  /// **'List density'**
  String get listDensity;

  /// No description provided for @densityComfortable.
  ///
  /// In en, this message translates to:
  /// **'Comfortable'**
  String get densityComfortable;

  /// No description provided for @densityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get densityCompact;

  /// No description provided for @hapticsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get hapticsEnabled;

  /// No description provided for @onboardingTitle1.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Fox List'**
  String get onboardingTitle1;

  /// No description provided for @onboardingBody1.
  ///
  /// In en, this message translates to:
  /// **'A free, private notes app. No account and no cloud.'**
  String get onboardingBody1;

  /// No description provided for @onboardingTitle2.
  ///
  /// In en, this message translates to:
  /// **'Your notes stay on this device'**
  String get onboardingTitle2;

  /// No description provided for @onboardingBody2.
  ///
  /// In en, this message translates to:
  /// **'Everything is stored locally. Export a backup whenever you want.'**
  String get onboardingBody2;

  /// No description provided for @onboardingTitle3.
  ///
  /// In en, this message translates to:
  /// **'Find things fast'**
  String get onboardingTitle3;

  /// No description provided for @onboardingBody3.
  ///
  /// In en, this message translates to:
  /// **'Organise with folders and tags. Swipe a note right to pin it.'**
  String get onboardingBody3;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingStart.
  ///
  /// In en, this message translates to:
  /// **'Start writing'**
  String get onboardingStart;

  /// No description provided for @onboardingSample.
  ///
  /// In en, this message translates to:
  /// **'Add a sample note'**
  String get onboardingSample;

  /// No description provided for @sampleNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Fox List'**
  String get sampleNoteTitle;

  /// No description provided for @sampleNoteBody.
  ///
  /// In en, this message translates to:
  /// **'This is a sample note. Swipe it to pin it, or swipe the other way to delete it. Remove it any time and your other notes stay untouched.'**
  String get sampleNoteBody;

  /// No description provided for @sampleNoteAdded.
  ///
  /// In en, this message translates to:
  /// **'Sample note added'**
  String get sampleNoteAdded;

  /// No description provided for @removeSampleNote.
  ///
  /// In en, this message translates to:
  /// **'Remove sample note'**
  String get removeSampleNote;

  /// No description provided for @swipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a note to pin it, or swipe the other way to delete it.'**
  String get swipeHint;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @folderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder has no notes yet.'**
  String get folderEmpty;

  /// No description provided for @showAllNotes.
  ///
  /// In en, this message translates to:
  /// **'Show all notes'**
  String get showAllNotes;

  /// No description provided for @widgetQuickCapture.
  ///
  /// In en, this message translates to:
  /// **'Quick capture'**
  String get widgetQuickCapture;

  /// No description provided for @widgetNewNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get widgetNewNote;

  /// No description provided for @widgetRecentNotes.
  ///
  /// In en, this message translates to:
  /// **'Recent notes'**
  String get widgetRecentNotes;

  /// No description provided for @widgetNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get widgetNoNotes;

  /// No description provided for @widgetUntitledNote.
  ///
  /// In en, this message translates to:
  /// **'Untitled note'**
  String get widgetUntitledNote;

  /// No description provided for @widgetHiddenTitles.
  ///
  /// In en, this message translates to:
  /// **'Titles hidden'**
  String get widgetHiddenTitles;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'ar',
        'bn',
        'cs',
        'da',
        'de',
        'el',
        'en',
        'es',
        'fi',
        'fr',
        'he',
        'hi',
        'id',
        'it',
        'ja',
        'ko',
        'ms',
        'nl',
        'pl',
        'pt',
        'ro',
        'ru',
        'sv',
        'th',
        'tr',
        'uk',
        'vi',
        'zh'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'es':
      {
        switch (locale.countryCode) {
          case '419':
            return AppLocalizationsEs419();
        }
        break;
      }
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
          case 'PT':
            return AppLocalizationsPtPt();
        }
        break;
      }
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'bn':
      return AppLocalizationsBn();
    case 'cs':
      return AppLocalizationsCs();
    case 'da':
      return AppLocalizationsDa();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fi':
      return AppLocalizationsFi();
    case 'fr':
      return AppLocalizationsFr();
    case 'he':
      return AppLocalizationsHe();
    case 'hi':
      return AppLocalizationsHi();
    case 'id':
      return AppLocalizationsId();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'ms':
      return AppLocalizationsMs();
    case 'nl':
      return AppLocalizationsNl();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'ro':
      return AppLocalizationsRo();
    case 'ru':
      return AppLocalizationsRu();
    case 'sv':
      return AppLocalizationsSv();
    case 'th':
      return AppLocalizationsTh();
    case 'tr':
      return AppLocalizationsTr();
    case 'uk':
      return AppLocalizationsUk();
    case 'vi':
      return AppLocalizationsVi();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
