// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Danish (`da`).
class AppLocalizationsDa extends AppLocalizations {
  AppLocalizationsDa([String locale = 'da']) : super(locale);

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => 'Indstillinger';

  @override
  String get search => 'Søg...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'Ingen noter endnu...';

  @override
  String get noNotesMatchSearch => 'Ingen noter matcher din søgning.';

  @override
  String get selectNoteToEdit => 'Vælg en note, der skal redigeres';

  @override
  String get noteNotFound => 'Note ikke fundet';

  @override
  String get reminder => 'Reminder';

  @override
  String get setReminder => 'Set reminder';

  @override
  String get editReminder => 'Edit reminder';

  @override
  String get clearReminder => 'Clear reminder';

  @override
  String get reminderDate => 'Date';

  @override
  String get reminderTime => 'Time';

  @override
  String get reminderInPast => 'Choose a time in the future.';

  @override
  String get reminderSet => 'Reminder set';

  @override
  String get reminderCleared => 'Reminder cleared';

  @override
  String reminderAt(String date) {
    return 'Reminder: $date';
  }

  @override
  String get reminders => 'Reminders';

  @override
  String get notificationsOn => 'Notifications are on';

  @override
  String get notificationsOff => 'Notifications are off';

  @override
  String get notificationsOffExplanation =>
      'Reminders are saved but will not appear until you allow notifications in system settings.';

  @override
  String get notificationSettings => 'Notification settings';

  @override
  String get openSettings => 'Open settings';

  @override
  String get exactAlarmsOff => 'Exact alarms are off';

  @override
  String get exactAlarmsExplanation =>
      'Reminders may arrive a few minutes late until you allow exact alarms in system settings.';

  @override
  String get exactAlarmSettings => 'Allow exact alarms';

  @override
  String get remindersUnsupported =>
      'Reminders are not available on this device.';

  @override
  String get remindersUnavailable => 'Could not read reminder settings';

  @override
  String get folders => 'Mapper';

  @override
  String get viewOptions => 'Visningsmuligheder';

  @override
  String get toggleTheme => 'Skift tema';

  @override
  String get clearFolderFilter => 'Ryd mappefilter';

  @override
  String get unfiled => 'Uden mappe';

  @override
  String get unknown => 'Ukendt';

  @override
  String get allNotes => 'Alle noter';

  @override
  String get newFolderName => 'Nyt mappenavn...';

  @override
  String get renameFolder => 'Omdøb mappe';

  @override
  String get folderName => 'Mappenavn';

  @override
  String get deleteFolder => 'Slet mappe?';

  @override
  String get deleteFolderMessage =>
      'Noter i denne mappe slettes ikke, de bliver arkiveret uden mappe.';

  @override
  String get rename => 'Omdøb';

  @override
  String get delete => 'Slet';

  @override
  String get cancel => 'Annuller';

  @override
  String get close => 'Luk';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => 'Slet note?';

  @override
  String get deleteNoteMessage =>
      'Er du sikker på, at du vil slette denne note?';

  @override
  String get noteDeleted => 'Note slettet';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'Fortryd';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'Notetitel...';

  @override
  String get back => 'Tilbage';

  @override
  String get folder => 'Mappe';

  @override
  String get tags => 'Tags';

  @override
  String get noteColour => 'Notefarve';

  @override
  String get hideFormattingToolbar => 'Skjul formateringsværktøjslinje';

  @override
  String get showFormattingToolbar => 'Vis formateringsværktøjslinje';

  @override
  String get unpin => 'Frigør';

  @override
  String get pin => 'Fastgør';

  @override
  String get startTyping => 'Begynd at skrive...';

  @override
  String get manageTags => 'Administrer tags';

  @override
  String get newTag => 'Nyt tag...';

  @override
  String get moveToFolder => 'Flyt til mappe';

  @override
  String get noFolder => 'Ingen mappe';

  @override
  String get note => 'Note';

  @override
  String get noteCannotBeEmpty => 'Noten må ikke være tom';

  @override
  String get brokenNoteTitle => 'This note could not be opened';

  @override
  String get brokenNoteMessage =>
      'The saved content is not valid rich text. It is shown exactly as stored below and Fox List will not overwrite it.';

  @override
  String get copyRawContent => 'Copy raw content';

  @override
  String get rawContentCopied => 'Raw content copied';

  @override
  String get repairNotes => 'Repair notes';

  @override
  String get repairNotesMessage =>
      'These notes contain content Fox List cannot read. Copy the raw data out before deleting them.';

  @override
  String get noBrokenNotes => 'No notes need repair';

  @override
  String get savingTitleOnly => 'Gemmer note kun med titel';

  @override
  String get linkAddLabel => 'Add link';

  @override
  String get linkEditLabel => 'Edit link';

  @override
  String get invalidUrl => 'Enter a valid URL';

  @override
  String get openLinkTitle => 'Open link';

  @override
  String get openLinkAction => 'Open';

  @override
  String openLinkConfirm(String url) {
    return 'Open this link?\n\n$url';
  }

  @override
  String errorOpeningLink(String error) {
    return 'Could not open link: $error';
  }

  @override
  String get linkTooltip => 'Add or edit link';

  @override
  String get linkApply => 'Apply';

  @override
  String get removeLink => 'Remove link';

  @override
  String get linkUnavailable => 'This device cannot open that link.';

  @override
  String get retry => 'Retry';

  @override
  String errorSavingNote(String error) {
    return 'Fejl ved lagring: $error';
  }

  @override
  String errorSavingSettings(String error) {
    return 'Indstillingerne kunne ikke gemmes: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'Fejl ved sletning: $error';
  }

  @override
  String get sortBy => 'Sorter efter';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => 'Dato (nyeste først)';

  @override
  String get dateOldestFirst => 'Dato (ældste først)';

  @override
  String get titleAZ => 'Titel (A-Z)';

  @override
  String get titleZA => 'Titel (Z-A)';

  @override
  String get showTags => 'Vis tags';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => 'Vis forhåndsvisning';

  @override
  String get alternatingRowColors => 'Skiftende rækkefarver';

  @override
  String get animateAddButton => 'Animer tilføj-knap';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(Uden titel)';

  @override
  String get today => 'I dag';

  @override
  String get language => 'Sprog';

  @override
  String get accentColor => 'Accentfarve';

  @override
  String get systemDefault => 'Systemstandard';

  @override
  String get emptyNoteDiscarded => 'Tom note kasseret';

  @override
  String get folderAlreadyExists => 'A folder with this name already exists';

  @override
  String get tagAlreadyExists => 'A tag with this name already exists';

  @override
  String get searchLanguages => 'Search languages';

  @override
  String tooLong(int count) {
    return 'Too long: maximum $count characters';
  }

  @override
  String get renameTag => 'Rename tag';

  @override
  String get tagName => 'Tag name';

  @override
  String get deleteTag => 'Delete tag?';

  @override
  String get deleteTagMessage =>
      'This removes the tag from every note. The notes themselves are kept.';

  @override
  String get noTags => 'No tags yet';

  @override
  String tagNoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String tagRenamed(String tag) {
    return 'Tag renamed to $tag';
  }

  @override
  String get tagFilter => 'Tag filter';

  @override
  String get saveFailed => 'Dine ændringer kunne ikke gemmes. Prøv igen.';

  @override
  String startupError(String error) {
    return 'Der opstod en fejl ved start af Fox List.\n\nPrøv at rydde appdata eller geninstaller.\n\nFejl: $error';
  }

  @override
  String get copyBackup => 'Copy backup to clipboard';

  @override
  String get backupCopied => 'Backup copied to the clipboard';

  @override
  String backupFailed(String error) {
    return 'Could not create a backup: $error';
  }

  @override
  String get searchScopeAll => 'All notes';

  @override
  String get searchScopeFolder => 'This folder';

  @override
  String get filterPinned => 'Pinned';

  @override
  String get filterTag => 'Tag';

  @override
  String get filterColor => 'Colour';

  @override
  String get filterDateRange => 'Date range';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String searchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
      zero: 'No results',
    );
    return '$_temp0';
  }

  @override
  String get insertImage => 'Insert image';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get imageUnavailable => 'Image unavailable';

  @override
  String get imageInsertFailed => 'Could not add the image';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get addFolder => 'Add folder';

  @override
  String get folderActions => 'Folder actions';

  @override
  String get appearance => 'Appearance';

  @override
  String get folderAppearance => 'Folder icon and colour';

  @override
  String get folderIcon => 'Icon';

  @override
  String get folderColour => 'Colour';

  @override
  String get noIcon => 'No icon';

  @override
  String get save => 'Save';

  @override
  String get noColour => 'No colour';

  @override
  String get folderColourTeal => 'Teal';

  @override
  String get folderIconWork => 'Work';

  @override
  String get folderIconHome => 'Home';

  @override
  String get folderIconStar => 'Star';

  @override
  String get folderIconBook => 'Book';

  @override
  String get folderIconIdea => 'Idea';

  @override
  String get folderIconShopping => 'Shopping';

  @override
  String get folderIconSchool => 'School';

  @override
  String get folderIconHeart => 'Heart';

  @override
  String get folderIconTravel => 'Travel';

  @override
  String get saveNote => 'Save note';

  @override
  String get moreFormatting => 'More formatting';

  @override
  String get noteColourRed => 'Red';

  @override
  String get noteColourDeepOrange => 'Deep orange';

  @override
  String get noteColourAmber => 'Amber';

  @override
  String get noteColourGreen => 'Green';

  @override
  String get noteColourBlue => 'Blue';

  @override
  String get noteColourPurple => 'Purple';

  @override
  String get noteColourBrown => 'Brown';

  @override
  String get noteColourBlueGrey => 'Blue grey';

  @override
  String get accentColourSageGreen => 'Sage green';

  @override
  String get accentColourSteelBlue => 'Steel blue';

  @override
  String get accentColourTerracotta => 'Terracotta';

  @override
  String get accentColourPlum => 'Plum';

  @override
  String get accentColourCrimson => 'Crimson';

  @override
  String get accentColourTeal => 'Teal';

  @override
  String get accentColourAmberGold => 'Amber gold';

  @override
  String get accentColourSlate => 'Slate';

  @override
  String get accentColourRose => 'Rose';

  @override
  String get accentColourIndigo => 'Indigo';

  @override
  String get dataSection => 'Data';

  @override
  String get exportNotes => 'Export all notes';

  @override
  String get exportNotesSubtitle => 'Zip with a JSON backup and Markdown files';

  @override
  String get exportInProgress => 'Exporting notes...';

  @override
  String exportComplete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count notes',
      one: 'Exported 1 note',
    );
    return '$_temp0';
  }

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String exportShareFailed(String error) {
    return 'Export saved, but sharing failed: $error';
  }

  @override
  String get importBackup => 'Import a Fox List backup';

  @override
  String get importBackupSubtitle =>
      'Flet noter fra en Fox List-backup, krypteret eller ej';

  @override
  String get importInProgress => 'Importing notes...';

  @override
  String importComplete(int added, int updated, int skipped) {
    return '$added added, $updated updated, $skipped skipped';
  }

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get encryptExport => 'Kryptér eksport';

  @override
  String get encryptExportSubtitle =>
      'Der kræves en adgangssætning for at åbne backupen';

  @override
  String get openEncryptedBackup => 'Åbn krypteret backup';

  @override
  String get passphrase => 'Adgangssætning';

  @override
  String get confirmPassphrase => 'Bekræft adgangssætning';

  @override
  String get passphraseRequired => 'Indtast en adgangssætning';

  @override
  String get passphraseTooShort => 'Brug mindst 8 tegn';

  @override
  String get passphraseMismatch => 'Adgangssætningerne er ikke ens';

  @override
  String get passphraseNoRecovery =>
      'Der er ingen gendannelse. Mister du denne adgangssætning, kan ingen åbne backupen.';

  @override
  String get storageUsed => 'Storage used';

  @override
  String get storageUsageUnavailable => 'Not available';

  @override
  String attachmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attachments',
      one: '1 attachment',
      zero: 'No attachments',
    );
    return '$_temp0';
  }

  @override
  String get noNotesMatchFilters => 'No notes match the filters.';

  @override
  String dateRangeValue(String start, String end) {
    return '$start to $end';
  }

  @override
  String get about => 'About';

  @override
  String get aboutTagline => 'A simple, local-first notes app.';

  @override
  String versionBuild(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get openSourceLine => 'Fox List is free and open source.';

  @override
  String get repository => 'Source code';

  @override
  String get github => 'GitHub';

  @override
  String get licence => 'Licence';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyStatement =>
      'Everything stays on this device. No accounts, no analytics, no network requests.';

  @override
  String madeBy(String team) {
    return 'Made by $team';
  }

  @override
  String get openSourceLicences => 'Open source licences';

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get linkCopyFailed => 'Could not copy the link';

  @override
  String get googlePlay => 'Google Play';

  @override
  String get appStore => 'App Store';

  @override
  String get linkOpenFailed => 'Could not open the link';

  @override
  String get versionUnknown => 'Version unavailable';

  @override
  String get shareNote => 'Share note';

  @override
  String get addToExistingNote => 'Add to existing note';

  @override
  String get shareAsMarkdown => 'Markdown (.md)';

  @override
  String get shareAsPlainText => 'Plain text (.txt)';

  @override
  String get shareAsHtml => 'HTML (.html)';

  @override
  String errorSharingNote(String error) {
    return 'Could not share note: $error';
  }

  @override
  String get trash => 'Papirkurv';

  @override
  String get trashEmpty => 'Papirkurven er tom';

  @override
  String get trashRetentionInfo =>
      'Noter i papirkurven slettes permanent efter 30 dage.';

  @override
  String get restore => 'Gendan';

  @override
  String get deleteForever => 'Slet permanent';

  @override
  String get deleteForeverConfirm =>
      'Denne note slettes permanent. Det kan ikke fortrydes.';

  @override
  String get emptyTrash => 'Tøm papirkurv';

  @override
  String get emptyTrashConfirm =>
      'Alle noter i papirkurven slettes permanent. Det kan ikke fortrydes.';

  @override
  String errorRestoringNote(String error) {
    return 'Fejl ved gendannelse af note: $error';
  }

  @override
  String errorDeletingForever(String error) {
    return 'Fejl ved sletning af note: $error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return 'Fejl ved tømning af papirkurv: $error';
  }

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get archivedNotes => 'Archived notes';

  @override
  String get allNotesArchived => 'All notes are archived';

  @override
  String get viewArchive => 'View archive';

  @override
  String get archiveEmpty => 'No archived notes';

  @override
  String get archiveHelp => 'About archived notes';

  @override
  String get archiveHelpMessage =>
      'Archived notes are hidden from the main list and search, but they stay on this device. Tap the restore button on a note to put it back in your list.';

  @override
  String get noteArchived => 'Note archived';

  @override
  String get includeArchivedNotes =>
      'Show archived notes in the list and search';

  @override
  String errorArchivingNote(String error) {
    return 'Could not archive note: $error';
  }

  @override
  String errorUnarchivingNote(String error) {
    return 'Could not restore archived note: $error';
  }

  @override
  String get moreActions => 'Flere handlinger';

  @override
  String get listDensity => 'Listetæthed';

  @override
  String get densityComfortable => 'Komfortabel';

  @override
  String get densityCompact => 'Kompakt';

  @override
  String get hapticsEnabled => 'Haptisk feedback';

  @override
  String get onboardingTitle1 => 'Welcome to Fox List';

  @override
  String get onboardingBody1 =>
      'A free, private notes app. No account and no cloud.';

  @override
  String get onboardingTitle2 => 'Your notes stay on this device';

  @override
  String get onboardingBody2 =>
      'Everything is stored locally. Export a backup whenever you want.';

  @override
  String get onboardingTitle3 => 'Find things fast';

  @override
  String get onboardingBody3 =>
      'Organise with folders and tags. Swipe a note right to pin it.';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingStart => 'Start writing';

  @override
  String get onboardingSample => 'Add a sample note';

  @override
  String get sampleNoteTitle => 'Welcome to Fox List';

  @override
  String get sampleNoteBody =>
      'This is a sample note. Swipe it right to pin it, or left to delete it. Remove it any time and your other notes stay untouched.';

  @override
  String get sampleNoteAdded => 'Sample note added';

  @override
  String get removeSampleNote => 'Remove sample note';

  @override
  String get swipeHint => 'Swipe a note right to pin it, left to delete it.';

  @override
  String get gotIt => 'Got it';

  @override
  String get folderEmpty => 'This folder has no notes yet.';

  @override
  String get showAllNotes => 'Show all notes';

  @override
  String get widgetQuickCapture => 'Quick capture';

  @override
  String get widgetNewNote => 'New note';

  @override
  String get widgetRecentNotes => 'Recent notes';

  @override
  String get widgetNoNotes => 'No notes yet';

  @override
  String get widgetUntitledNote => 'Untitled note';

  @override
  String get widgetHiddenTitles => 'Titles hidden';
}
