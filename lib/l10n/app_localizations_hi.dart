// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get search => 'खोजें...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'अभी तक कोई नोट नहीं...';

  @override
  String get noNotesMatchSearch => 'आपकी खोज से मेल खाने वाला कोई नोट नहीं।';

  @override
  String get selectNoteToEdit => 'संपादित करने के लिए एक नोट चुनें';

  @override
  String get noteNotFound => 'नोट नहीं मिला';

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
  String get folders => 'फ़ोल्डर';

  @override
  String get viewOptions => 'दृश्य विकल्प';

  @override
  String get toggleTheme => 'थीम बदलें';

  @override
  String get clearFolderFilter => 'फ़ोल्डर फ़िल्टर हटाएं';

  @override
  String get unfiled => 'अवर्गीकृत';

  @override
  String get unknown => 'अज्ञात';

  @override
  String get allNotes => 'सभी नोट्स';

  @override
  String get newFolderName => 'नया फ़ोल्डर नाम...';

  @override
  String get renameFolder => 'फ़ोल्डर का नाम बदलें';

  @override
  String get folderName => 'फ़ोल्डर का नाम';

  @override
  String get deleteFolder => 'फ़ोल्डर हटाएं?';

  @override
  String get deleteFolderMessage =>
      'इस फ़ोल्डर के नोट्स हटाए नहीं जाएंगे, वे अवर्गीकृत हो जाएंगे।';

  @override
  String get rename => 'नाम बदलें';

  @override
  String get delete => 'हटाएं';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get close => 'बंद करें';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => 'नोट हटाएं?';

  @override
  String get deleteNoteMessage => 'क्या आप वाकई इस नोट को हटाना चाहते हैं?';

  @override
  String get noteDeleted => 'नोट हटाया गया';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'पूर्ववत करें';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'नोट शीर्षक...';

  @override
  String get back => 'वापस';

  @override
  String get folder => 'फ़ोल्डर';

  @override
  String get tags => 'टैग';

  @override
  String get noteColour => 'नोट का रंग';

  @override
  String get hideFormattingToolbar => 'फ़ॉर्मेटिंग टूलबार छुपाएं';

  @override
  String get showFormattingToolbar => 'फ़ॉर्मेटिंग टूलबार दिखाएं';

  @override
  String get unpin => 'अनपिन करें';

  @override
  String get pin => 'पिन करें';

  @override
  String get startTyping => 'लिखना शुरू करें...';

  @override
  String get manageTags => 'टैग प्रबंधित करें';

  @override
  String get newTag => 'नया टैग...';

  @override
  String get moveToFolder => 'फ़ोल्डर में ले जाएं';

  @override
  String get noFolder => 'कोई फ़ोल्डर नहीं';

  @override
  String get note => 'नोट';

  @override
  String get noteCannotBeEmpty => 'नोट खाली नहीं हो सकता';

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
  String get savingTitleOnly => 'केवल शीर्षक वाला नोट सहेजा जा रहा है';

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
    return 'सहेजने में त्रुटि: $error';
  }

  @override
  String errorSavingSettings(String error) {
    return 'सेटिंग्स सहेजी नहीं जा सकीं: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'हटाने में त्रुटि: $error';
  }

  @override
  String get sortBy => 'इसके अनुसार क्रमबद्ध करें';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => 'तिथि (नवीनतम पहले)';

  @override
  String get dateOldestFirst => 'तिथि (पुराना पहले)';

  @override
  String get titleAZ => 'शीर्षक (अ-ह)';

  @override
  String get titleZA => 'शीर्षक (ह-अ)';

  @override
  String get showTags => 'टैग दिखाएं';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => 'पूर्वावलोकन दिखाएं';

  @override
  String get alternatingRowColors => 'वैकल्पिक पंक्ति रंग';

  @override
  String get animateAddButton => 'जोड़ें बटन एनिमेट करें';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(शीर्षकहीन)';

  @override
  String get today => 'आज';

  @override
  String get language => 'भाषा';

  @override
  String get accentColor => 'एक्सेंट रंग';

  @override
  String get systemDefault => 'सिस्टम डिफ़ॉल्ट';

  @override
  String get emptyNoteDiscarded => 'खाली नोट हटा दिया गया';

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
      'आपके परिवर्तन सहेजे नहीं जा सके। कृपया पुनः प्रयास करें।';

  @override
  String startupError(String error) {
    return 'Fox List शुरू करते समय कुछ गलत हो गया।\n\nऐप डेटा साफ़ करने या पुनः इंस्टॉल करने का प्रयास करें।\n\nत्रुटि: $error';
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
      'Fox List बैकअप से नोट्स मिलाएँ, एन्क्रिप्टेड हो या नहीं';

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
  String get encryptExport => 'निर्यात एन्क्रिप्ट करें';

  @override
  String get encryptExportSubtitle => 'बैकअप खोलने के लिए पासफ़्रेज़ चाहिए';

  @override
  String get openEncryptedBackup => 'एन्क्रिप्टेड बैकअप खोलें';

  @override
  String get passphrase => 'पासफ़्रेज़';

  @override
  String get confirmPassphrase => 'पासफ़्रेज़ की पुष्टि करें';

  @override
  String get passphraseRequired => 'पासफ़्रेज़ दर्ज करें';

  @override
  String get passphraseTooShort => 'कम से कम 8 अक्षर इस्तेमाल करें';

  @override
  String get passphraseMismatch => 'पासफ़्रेज़ मेल नहीं खाते';

  @override
  String get passphraseNoRecovery =>
      'कोई रिकवरी नहीं है। यह पासफ़्रेज़ खोने पर कोई भी यह बैकअप नहीं खोल पाएगा।';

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
  String get trash => 'कचरा';

  @override
  String get trashEmpty => 'कचरा खाली है';

  @override
  String get trashRetentionInfo =>
      'कचरे में मौजूद नोट्स 30 दिनों बाद हमेशा के लिए हटा दिए जाते हैं।';

  @override
  String get restore => 'पुनर्स्थापित करें';

  @override
  String get deleteForever => 'हमेशा के लिए हटाएं';

  @override
  String get deleteForeverConfirm =>
      'यह नोट हमेशा के लिए हटा दिया जाएगा। इसे पूर्ववत नहीं किया जा सकता।';

  @override
  String get emptyTrash => 'कचरा खाली करें';

  @override
  String get emptyTrashConfirm =>
      'कचरे में मौजूद सभी नोट्स हमेशा के लिए हटा दिए जाएंगे। इसे पूर्ववत नहीं किया जा सकता।';

  @override
  String errorRestoringNote(String error) {
    return 'नोट पुनर्स्थापित करने में त्रुटि: $error';
  }

  @override
  String errorDeletingForever(String error) {
    return 'नोट हटाने में त्रुटि: $error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return 'कचरा खाली करने में त्रुटि: $error';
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
  String get moreActions => 'अधिक क्रियाएँ';

  @override
  String get listDensity => 'सूची घनत्व';

  @override
  String get densityComfortable => 'आरामदायक';

  @override
  String get densityCompact => 'संक्षिप्त';

  @override
  String get hapticsEnabled => 'स्पर्श प्रतिक्रिया';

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
