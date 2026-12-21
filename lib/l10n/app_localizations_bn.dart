// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bengali Bangla (`bn`).
class AppLocalizationsBn extends AppLocalizations {
  AppLocalizationsBn([String locale = 'bn']) : super(locale);

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => 'সেটিংস';

  @override
  String get search => 'অনুসন্ধান...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'এখনো কোনো নোট নেই...';

  @override
  String get noNotesMatchSearch => 'আপনার অনুসন্ধানের সাথে কোনো নোট মেলেনি।';

  @override
  String get selectNoteToEdit => 'সম্পাদনা করতে একটি নোট নির্বাচন করুন';

  @override
  String get noteNotFound => 'নোট পাওয়া যায়নি';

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
  String get folders => 'ফোল্ডার';

  @override
  String get viewOptions => 'দর্শন বিকল্প';

  @override
  String get toggleTheme => 'থিম পরিবর্তন';

  @override
  String get clearFolderFilter => 'ফোল্ডার ফিল্টার মুছুন';

  @override
  String get unfiled => 'ফোল্ডারবিহীন';

  @override
  String get unknown => 'অজানা';

  @override
  String get allNotes => 'সমস্ত নোট';

  @override
  String get newFolderName => 'নতুন ফোল্ডারের নাম...';

  @override
  String get renameFolder => 'ফোল্ডার পুনঃনামকরণ';

  @override
  String get folderName => 'ফোল্ডারের নাম';

  @override
  String get deleteFolder => 'ফোল্ডার মুছবেন?';

  @override
  String get deleteFolderMessage =>
      'এই ফোল্ডারের নোটগুলো মুছে যাবে না, সেগুলো ফোল্ডারবিহীন হিসেবে সংরক্ষিত থাকবে।';

  @override
  String get rename => 'পুনঃনামকরণ';

  @override
  String get delete => 'মুছুন';

  @override
  String get cancel => 'বাতিল';

  @override
  String get close => 'বন্ধ';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => 'নোট মুছবেন?';

  @override
  String get deleteNoteMessage => 'আপনি কি নিশ্চিত যে এই নোটটি মুছতে চান?';

  @override
  String get noteDeleted => 'নোট মুছে ফেলা হয়েছে';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'পূর্বাবস্থায় ফেরান';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'নোটের শিরোনাম...';

  @override
  String get back => 'পেছনে';

  @override
  String get folder => 'ফোল্ডার';

  @override
  String get tags => 'ট্যাগ';

  @override
  String get noteColour => 'নোটের রঙ';

  @override
  String get hideFormattingToolbar => 'ফরম্যাটিং টুলবার লুকান';

  @override
  String get showFormattingToolbar => 'ফরম্যাটিং টুলবার দেখান';

  @override
  String get unpin => 'আনপিন';

  @override
  String get pin => 'পিন';

  @override
  String get startTyping => 'লেখা শুরু করুন...';

  @override
  String get manageTags => 'ট্যাগ পরিচালনা';

  @override
  String get newTag => 'নতুন ট্যাগ...';

  @override
  String get moveToFolder => 'ফোল্ডারে সরান';

  @override
  String get noFolder => 'কোনো ফোল্ডার নেই';

  @override
  String get note => 'নোট';

  @override
  String get noteCannotBeEmpty => 'নোট খালি থাকতে পারে না';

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
  String get savingTitleOnly => 'শুধু শিরোনাম সহ নোট সংরক্ষণ করা হচ্ছে';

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
    return 'সংরক্ষণে ত্রুটি: $error';
  }

  @override
  String errorSavingSettings(String error) {
    return 'সেটিংস সংরক্ষণ করা যায়নি: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'মুছতে ত্রুটি: $error';
  }

  @override
  String get sortBy => 'সাজানোর ক্রম';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => 'তারিখ (নতুন আগে)';

  @override
  String get dateOldestFirst => 'তারিখ (পুরানো আগে)';

  @override
  String get titleAZ => 'শিরোনাম (অ-য)';

  @override
  String get titleZA => 'শিরোনাম (য-অ)';

  @override
  String get showTags => 'ট্যাগ দেখান';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => 'প্রিভিউ দেখান';

  @override
  String get alternatingRowColors => 'বিকল্প সারির রঙ';

  @override
  String get animateAddButton => 'যোগ বোতাম অ্যানিমেট করুন';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(শিরোনামহীন)';

  @override
  String get today => 'আজ';

  @override
  String get language => 'ভাষা';

  @override
  String get accentColor => 'অ্যাকসেন্ট রঙ';

  @override
  String get systemDefault => 'সিস্টেম ডিফল্ট';

  @override
  String get emptyNoteDiscarded => 'খালি নোট বাতিল করা হয়েছে';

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
      'আপনার পরিবর্তনগুলি সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।';

  @override
  String startupError(String error) {
    return 'Fox List শুরু করতে সমস্যা হয়েছে।\n\nঅনুগ্রহ করে অ্যাপ ডেটা মুছে আবার চেষ্টা করুন বা পুনরায় ইনস্টল করুন।\n\nত্রুটি: $error';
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
      'Fox List ব্যাকআপ থেকে নোট একত্র করুন, এনক্রিপ্টেড হোক বা না হোক';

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
  String get encryptExport => 'এক্সপোর্ট এনক্রিপ্ট করুন';

  @override
  String get encryptExportSubtitle => 'ব্যাকআপ খুলতে পাসফ্রেজ লাগবে';

  @override
  String get openEncryptedBackup => 'এনক্রিপ্ট করা ব্যাকআপ খুলুন';

  @override
  String get passphrase => 'পাসফ্রেজ';

  @override
  String get confirmPassphrase => 'পাসফ্রেজ নিশ্চিত করুন';

  @override
  String get passphraseRequired => 'একটি পাসফ্রেজ দিন';

  @override
  String get passphraseTooShort => 'অন্তত ৮টি অক্ষর ব্যবহার করুন';

  @override
  String get passphraseMismatch => 'পাসফ্রেজ দুটি মেলেনি';

  @override
  String get passphraseNoRecovery =>
      'কোনো রিকভারি নেই। এই পাসফ্রেজ হারালে কেউই ব্যাকআপটি খুলতে পারবে না।';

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
  String get trash => 'ট্র্যাশ';

  @override
  String get trashEmpty => 'ট্র্যাশ খালি';

  @override
  String get trashRetentionInfo =>
      'ট্র্যাশে থাকা নোট ৩০ দিন পরে স্থায়ীভাবে মুছে যায়।';

  @override
  String get restore => 'পুনরুদ্ধার করুন';

  @override
  String get deleteForever => 'স্থায়ীভাবে মুছুন';

  @override
  String get deleteForeverConfirm =>
      'এই নোটটি স্থায়ীভাবে মুছে যাবে। এটি ফেরানো যাবে না।';

  @override
  String get emptyTrash => 'ট্র্যাশ খালি করুন';

  @override
  String get emptyTrashConfirm =>
      'ট্র্যাশের সব নোট স্থায়ীভাবে মুছে যাবে। এটি ফেরানো যাবে না।';

  @override
  String errorRestoringNote(String error) {
    return 'নোট পুনরুদ্ধারে ত্রুটি: $error';
  }

  @override
  String errorDeletingForever(String error) {
    return 'নোট মুছতে ত্রুটি: $error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return 'ট্র্যাশ খালি করতে ত্রুটি: $error';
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
  String get moreActions => 'আরও কাজ';

  @override
  String get listDensity => 'তালিকার ঘনত্ব';

  @override
  String get densityComfortable => 'আরামদায়ক';

  @override
  String get densityCompact => 'কম্প্যাক্ট';

  @override
  String get hapticsEnabled => 'স্পর্শ প্রতিক্রিয়া';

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
