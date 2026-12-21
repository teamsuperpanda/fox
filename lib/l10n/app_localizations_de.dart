// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get search => 'Suchen...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'Noch keine Notizen...';

  @override
  String get noNotesMatchSearch =>
      'Keine Notizen stimmen mit deiner Suche überein.';

  @override
  String get selectNoteToEdit => 'Notiz zum Bearbeiten auswählen';

  @override
  String get noteNotFound => 'Notiz nicht gefunden';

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
  String get folders => 'Ordner';

  @override
  String get viewOptions => 'Ansichtsoptionen';

  @override
  String get toggleTheme => 'Design wechseln';

  @override
  String get clearFolderFilter => 'Ordnerfilter entfernen';

  @override
  String get unfiled => 'Ohne Ordner';

  @override
  String get unknown => 'Unbekannt';

  @override
  String get allNotes => 'Alle Notizen';

  @override
  String get newFolderName => 'Neuer Ordnername...';

  @override
  String get renameFolder => 'Ordner umbenennen';

  @override
  String get folderName => 'Ordnername';

  @override
  String get deleteFolder => 'Ordner löschen?';

  @override
  String get deleteFolderMessage =>
      'Notizen in diesem Ordner werden nicht gelöscht, sie werden keinem Ordner zugeordnet.';

  @override
  String get rename => 'Umbenennen';

  @override
  String get delete => 'Löschen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get close => 'Schließen';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => 'Notiz löschen?';

  @override
  String get deleteNoteMessage =>
      'Bist du sicher, dass du diese Notiz löschen möchtest?';

  @override
  String get noteDeleted => 'Notiz gelöscht';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'Rückgängig';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'Notiztitel...';

  @override
  String get back => 'Zurück';

  @override
  String get folder => 'Ordner';

  @override
  String get tags => 'Tags';

  @override
  String get noteColour => 'Notizfarbe';

  @override
  String get hideFormattingToolbar => 'Formatierungsleiste ausblenden';

  @override
  String get showFormattingToolbar => 'Formatierungsleiste einblenden';

  @override
  String get unpin => 'Lösen';

  @override
  String get pin => 'Anheften';

  @override
  String get startTyping => 'Beginne zu schreiben...';

  @override
  String get manageTags => 'Tags verwalten';

  @override
  String get newTag => 'Neues Tag...';

  @override
  String get moveToFolder => 'In Ordner verschieben';

  @override
  String get noFolder => 'Kein Ordner';

  @override
  String get note => 'Notiz';

  @override
  String get noteCannotBeEmpty => 'Notiz darf nicht leer sein';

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
  String get savingTitleOnly => 'Notiz nur mit Titel speichern';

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
    return 'Fehler beim Speichern: $error';
  }

  @override
  String errorSavingSettings(String error) {
    return 'Einstellungen konnten nicht gespeichert werden: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'Fehler beim Löschen: $error';
  }

  @override
  String get sortBy => 'Sortieren nach';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => 'Datum (neueste zuerst)';

  @override
  String get dateOldestFirst => 'Datum (älteste zuerst)';

  @override
  String get titleAZ => 'Titel (A-Z)';

  @override
  String get titleZA => 'Titel (Z-A)';

  @override
  String get showTags => 'Tags anzeigen';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => 'Vorschau anzeigen';

  @override
  String get alternatingRowColors => 'Abwechselnde Zeilenfarben';

  @override
  String get animateAddButton => 'Hinzufügen-Button animieren';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(Ohne Titel)';

  @override
  String get today => 'Heute';

  @override
  String get language => 'Sprache';

  @override
  String get accentColor => 'Akzentfarbe';

  @override
  String get systemDefault => 'Systemstandard';

  @override
  String get emptyNoteDiscarded => 'Leere Notiz verworfen';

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
  String get saveFailed =>
      'Änderungen konnten nicht gespeichert werden. Bitte versuche es erneut.';

  @override
  String startupError(String error) {
    return 'Beim Starten von Fox List ist ein Fehler aufgetreten.\n\nVersuche, die App-Daten zu löschen oder die App neu zu installieren.\n\nFehler: $error';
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
      'Notizen aus einem Fox List-Backup zusammenführen, ob verschlüsselt oder nicht';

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
  String get encryptExport => 'Export verschlüsseln';

  @override
  String get encryptExportSubtitle => 'Passphrase zum Öffnen des Backups nötig';

  @override
  String get openEncryptedBackup => 'Verschlüsseltes Backup öffnen';

  @override
  String get passphrase => 'Passphrase';

  @override
  String get confirmPassphrase => 'Passphrase bestätigen';

  @override
  String get passphraseRequired => 'Gib eine Passphrase ein';

  @override
  String get passphraseTooShort => 'Mindestens 8 Zeichen verwenden';

  @override
  String get passphraseMismatch => 'Die Passphrasen stimmen nicht überein';

  @override
  String get passphraseNoRecovery =>
      'Es gibt keine Wiederherstellung. Geht diese Passphrase verloren, kann das Backup von niemandem mehr geöffnet werden.';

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
  String get trash => 'Papierkorb';

  @override
  String get trashEmpty => 'Der Papierkorb ist leer';

  @override
  String get trashRetentionInfo =>
      'Notizen im Papierkorb werden nach 30 Tagen endgültig gelöscht.';

  @override
  String get restore => 'Wiederherstellen';

  @override
  String get deleteForever => 'Endgültig löschen';

  @override
  String get deleteForeverConfirm =>
      'Diese Notiz wird endgültig gelöscht. Das kann nicht rückgängig gemacht werden.';

  @override
  String get emptyTrash => 'Papierkorb leeren';

  @override
  String get emptyTrashConfirm =>
      'Alle Notizen im Papierkorb werden endgültig gelöscht. Das kann nicht rückgängig gemacht werden.';

  @override
  String errorRestoringNote(String error) {
    return 'Fehler beim Wiederherstellen der Notiz: $error';
  }

  @override
  String errorDeletingForever(String error) {
    return 'Fehler beim Löschen der Notiz: $error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return 'Fehler beim Leeren des Papierkorbs: $error';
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
  String get moreActions => 'Weitere Aktionen';

  @override
  String get listDensity => 'Listendichte';

  @override
  String get densityComfortable => 'Komfortabel';

  @override
  String get densityCompact => 'Kompakt';

  @override
  String get hapticsEnabled => 'Haptisches Feedback';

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
