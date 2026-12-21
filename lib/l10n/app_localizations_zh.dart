// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => '设置';

  @override
  String get search => '搜索...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => '还没有笔记...';

  @override
  String get noNotesMatchSearch => '没有匹配搜索的笔记。';

  @override
  String get selectNoteToEdit => '选择要编辑的笔记';

  @override
  String get noteNotFound => '未找到笔记';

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
  String get folders => '文件夹';

  @override
  String get viewOptions => '显示选项';

  @override
  String get toggleTheme => '切换主题';

  @override
  String get clearFolderFilter => '清除文件夹筛选';

  @override
  String get unfiled => '未归档';

  @override
  String get unknown => '未知';

  @override
  String get allNotes => '所有笔记';

  @override
  String get newFolderName => '新文件夹名称...';

  @override
  String get renameFolder => '重命名文件夹';

  @override
  String get folderName => '文件夹名称';

  @override
  String get deleteFolder => '删除文件夹？';

  @override
  String get deleteFolderMessage => '此文件夹中的笔记不会被删除，将变为未归档状态。';

  @override
  String get rename => '重命名';

  @override
  String get delete => '删除';

  @override
  String get cancel => '取消';

  @override
  String get close => '关闭';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => '删除笔记？';

  @override
  String get deleteNoteMessage => '确定要删除此笔记吗？';

  @override
  String get noteDeleted => '笔记已删除';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => '撤销';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => '笔记标题...';

  @override
  String get back => '返回';

  @override
  String get folder => '文件夹';

  @override
  String get tags => '标签';

  @override
  String get noteColour => '笔记颜色';

  @override
  String get hideFormattingToolbar => '隐藏格式工具栏';

  @override
  String get showFormattingToolbar => '显示格式工具栏';

  @override
  String get unpin => '取消置顶';

  @override
  String get pin => '置顶';

  @override
  String get startTyping => '开始输入...';

  @override
  String get manageTags => '管理标签';

  @override
  String get newTag => '新标签...';

  @override
  String get moveToFolder => '移至文件夹';

  @override
  String get noFolder => '无文件夹';

  @override
  String get note => '笔记';

  @override
  String get noteCannotBeEmpty => '笔记不能为空';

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
  String get savingTitleOnly => '仅保存标题';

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
    return '保存出错：$error';
  }

  @override
  String errorSavingSettings(String error) {
    return '无法保存设置：$error';
  }

  @override
  String errorDeletingNote(String error) {
    return '删除出错：$error';
  }

  @override
  String get sortBy => '排序方式';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => '日期（最新优先）';

  @override
  String get dateOldestFirst => '日期（最旧优先）';

  @override
  String get titleAZ => '标题 (A-Z)';

  @override
  String get titleZA => '标题 (Z-A)';

  @override
  String get showTags => '显示标签';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => '显示预览';

  @override
  String get alternatingRowColors => '交替行颜色';

  @override
  String get animateAddButton => '添加按钮动画';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '（无标题）';

  @override
  String get today => '今天';

  @override
  String get language => '语言';

  @override
  String get accentColor => '强调色';

  @override
  String get systemDefault => '系统默认';

  @override
  String get emptyNoteDiscarded => '空笔记已丢弃';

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
  String get saveFailed => '无法保存你的更改。请重试。';

  @override
  String startupError(String error) {
    return 'Fox List 启动时出现问题。\n\n请尝试清除应用数据或重新安装。\n\n错误：$error';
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
  String get importBackupSubtitle => '合并 Fox List 备份中的笔记，加密或未加密均可';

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
  String get encryptExport => '加密导出';

  @override
  String get encryptExportSubtitle => '打开备份需要密码短语';

  @override
  String get openEncryptedBackup => '打开加密备份';

  @override
  String get passphrase => '密码短语';

  @override
  String get confirmPassphrase => '确认密码短语';

  @override
  String get passphraseRequired => '输入密码短语';

  @override
  String get passphraseTooShort => '至少使用 8 个字符';

  @override
  String get passphraseMismatch => '密码短语不一致';

  @override
  String get passphraseNoRecovery => '没有找回方式。一旦丢失此密码短语，任何人都无法打开此备份。';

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
  String get trash => '回收站';

  @override
  String get trashEmpty => '回收站是空的';

  @override
  String get trashRetentionInfo => '回收站中的笔记将在 30 天后永久删除。';

  @override
  String get restore => '恢复';

  @override
  String get deleteForever => '永久删除';

  @override
  String get deleteForeverConfirm => '此笔记将被永久删除，无法撤销。';

  @override
  String get emptyTrash => '清空回收站';

  @override
  String get emptyTrashConfirm => '回收站中的所有笔记将被永久删除，无法撤销。';

  @override
  String errorRestoringNote(String error) {
    return '恢复笔记时出错：$error';
  }

  @override
  String errorDeletingForever(String error) {
    return '删除笔记时出错：$error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return '清空回收站时出错：$error';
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
  String get moreActions => '更多操作';

  @override
  String get listDensity => '列表密度';

  @override
  String get densityComfortable => '宽松';

  @override
  String get densityCompact => '紧凑';

  @override
  String get hapticsEnabled => '触感反馈';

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

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get appTitle => 'Fox List';

  @override
  String get settingsTitle => '設定';

  @override
  String get search => '搜尋...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => '還沒有筆記...';

  @override
  String get noNotesMatchSearch => '沒有符合搜尋的筆記。';

  @override
  String get selectNoteToEdit => '選擇要編輯的筆記';

  @override
  String get noteNotFound => '找不到筆記';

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
  String get folders => '資料夾';

  @override
  String get viewOptions => '顯示選項';

  @override
  String get toggleTheme => '切換主題';

  @override
  String get clearFolderFilter => '清除資料夾篩選';

  @override
  String get unfiled => '未歸檔';

  @override
  String get unknown => '未知';

  @override
  String get allNotes => '所有筆記';

  @override
  String get newFolderName => '新資料夾名稱...';

  @override
  String get renameFolder => '重新命名資料夾';

  @override
  String get folderName => '資料夾名稱';

  @override
  String get deleteFolder => '刪除資料夾？';

  @override
  String get deleteFolderMessage => '此資料夾中的筆記不會被刪除，將變為未歸檔狀態。';

  @override
  String get rename => '重新命名';

  @override
  String get delete => '刪除';

  @override
  String get cancel => '取消';

  @override
  String get close => '關閉';

  @override
  String get whatsNew => 'What\'s new';

  @override
  String get deleteNote => '刪除筆記？';

  @override
  String get deleteNoteMessage => '確定要刪除此筆記嗎？';

  @override
  String get noteDeleted => '筆記已刪除';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => '復原';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => '筆記標題...';

  @override
  String get back => '返回';

  @override
  String get folder => '資料夾';

  @override
  String get tags => '標籤';

  @override
  String get noteColour => '筆記顏色';

  @override
  String get hideFormattingToolbar => '隱藏格式工具列';

  @override
  String get showFormattingToolbar => '顯示格式工具列';

  @override
  String get unpin => '取消釘選';

  @override
  String get pin => '釘選';

  @override
  String get startTyping => '開始輸入...';

  @override
  String get manageTags => '管理標籤';

  @override
  String get newTag => '新標籤...';

  @override
  String get moveToFolder => '移至資料夾';

  @override
  String get noFolder => '無資料夾';

  @override
  String get note => '筆記';

  @override
  String get noteCannotBeEmpty => '筆記不能為空';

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
  String get savingTitleOnly => '僅儲存標題';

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
    return '儲存出錯：$error';
  }

  @override
  String errorSavingSettings(String error) {
    return '無法儲存設定：$error';
  }

  @override
  String errorDeletingNote(String error) {
    return '刪除出錯：$error';
  }

  @override
  String get sortBy => '排序方式';

  @override
  String sortForFolder(String folder) {
    return 'Sort by ($folder)';
  }

  @override
  String get dateNewestFirst => '日期（最新優先）';

  @override
  String get dateOldestFirst => '日期（最舊優先）';

  @override
  String get titleAZ => '標題 (A-Z)';

  @override
  String get titleZA => '標題 (Z-A)';

  @override
  String get showTags => '顯示標籤';

  @override
  String get showTagFilter => 'Show Tag Filter';

  @override
  String get showNotePreviews => '顯示預覽';

  @override
  String get alternatingRowColors => '交替列顏色';

  @override
  String get animateAddButton => '新增按鈕動畫';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '（無標題）';

  @override
  String get today => '今天';

  @override
  String get language => '語言';

  @override
  String get accentColor => '強調色';

  @override
  String get systemDefault => '系統預設';

  @override
  String get emptyNoteDiscarded => '空筆記已丢弃';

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
  String get saveFailed => '無法儲存你的變更。請再試一次。';

  @override
  String startupError(String error) {
    return 'Fox List 啟動時出現問題。\n\n請嘗試清除應用程式資料或重新安裝。\n\n錯誤：$error';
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
  String get importBackupSubtitle => '合併 Fox List 備份中的筆記，加密或未加密皆可';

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
  String get encryptExport => '加密匯出';

  @override
  String get encryptExportSubtitle => '開啟備份需要通關密語';

  @override
  String get openEncryptedBackup => '開啟加密備份';

  @override
  String get passphrase => '通關密語';

  @override
  String get confirmPassphrase => '確認通關密語';

  @override
  String get passphraseRequired => '輸入通關密語';

  @override
  String get passphraseTooShort => '至少使用 8 個字元';

  @override
  String get passphraseMismatch => '通關密語不一致';

  @override
  String get passphraseNoRecovery => '無法復原。一旦遺失此通關密語，任何人都無法開啟此備份。';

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
  String get trash => '回收筒';

  @override
  String get trashEmpty => '回收筒是空的';

  @override
  String get trashRetentionInfo => '回收筒中的筆記將在 30 天後永久刪除。';

  @override
  String get restore => '還原';

  @override
  String get deleteForever => '永久刪除';

  @override
  String get deleteForeverConfirm => '此筆記將被永久刪除，無法復原。';

  @override
  String get emptyTrash => '清空回收筒';

  @override
  String get emptyTrashConfirm => '回收筒中的所有筆記將被永久刪除，無法復原。';

  @override
  String errorRestoringNote(String error) {
    return '還原筆記時發生錯誤：$error';
  }

  @override
  String errorDeletingForever(String error) {
    return '刪除筆記時發生錯誤：$error';
  }

  @override
  String errorEmptyingTrash(String error) {
    return '清空回收筒時發生錯誤：$error';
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
  String get moreActions => '更多操作';

  @override
  String get listDensity => '列表密度';

  @override
  String get densityComfortable => '寬鬆';

  @override
  String get densityCompact => '緊湊';

  @override
  String get hapticsEnabled => '觸覺回饋';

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
