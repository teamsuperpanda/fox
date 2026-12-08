// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appTitle => 'Fox';

  @override
  String get search => 'Пошук...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'Ще немає нотаток...';

  @override
  String get noNotesMatchSearch => 'Жодна нотатка не відповідає вашому пошуку.';

  @override
  String get folders => 'Папки';

  @override
  String get viewOptions => 'Параметри перегляду';

  @override
  String get toggleTheme => 'Змінити тему';

  @override
  String get clearFolderFilter => 'Очистити фільтр папок';

  @override
  String get unfiled => 'Без папки';

  @override
  String get unknown => 'Невідомо';

  @override
  String get allNotes => 'Усі нотатки';

  @override
  String get newFolderName => 'Назва нової папки...';

  @override
  String get renameFolder => 'Перейменувати папку';

  @override
  String get folderName => 'Назва папки';

  @override
  String get deleteFolder => 'Видалити папку?';

  @override
  String get deleteFolderMessage =>
      'Нотатки в цій папці не будуть видалені, вони стануть без папки.';

  @override
  String get rename => 'Перейменувати';

  @override
  String get delete => 'Видалити';

  @override
  String get cancel => 'Скасувати';

  @override
  String get close => 'Закрити';

  @override
  String get deleteNote => 'Видалити нотатку?';

  @override
  String get deleteNoteMessage => 'Ви впевнені, що хочете видалити цю нотатку?';

  @override
  String get noteDeleted => 'Нотатку видалено';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'Скасувати';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'Назва нотатки...';

  @override
  String get back => 'Назад';

  @override
  String get folder => 'Папка';

  @override
  String get tags => 'Теги';

  @override
  String get noteColour => 'Колір нотатки';

  @override
  String get hideFormattingToolbar => 'Приховати панель форматування';

  @override
  String get showFormattingToolbar => 'Показати панель форматування';

  @override
  String get unpin => 'Відкріпити';

  @override
  String get pin => 'Закріпити';

  @override
  String get startTyping => 'Почніть писати...';

  @override
  String get manageTags => 'Керувати тегами';

  @override
  String get newTag => 'Новий тег...';

  @override
  String get moveToFolder => 'Перемістити в папку';

  @override
  String get noFolder => 'Без папки';

  @override
  String get note => 'Нотатка';

  @override
  String get noteCannotBeEmpty => 'Нотатка не може бути порожньою';

  @override
  String get brokenNoteTitle => 'This note could not be opened';

  @override
  String get brokenNoteMessage =>
      'The saved content is not valid rich text. It is shown exactly as stored below and Fox will not overwrite it.';

  @override
  String get copyRawContent => 'Copy raw content';

  @override
  String get rawContentCopied => 'Raw content copied';

  @override
  String get repairNotes => 'Repair notes';

  @override
  String get repairNotesMessage =>
      'These notes contain content Fox cannot read. Copy the raw data out before deleting them.';

  @override
  String get noBrokenNotes => 'No notes need repair';

  @override
  String get savingTitleOnly => 'Збереження нотатки лише з назвою';

  @override
  String get saved => 'Saved';

  @override
  String get retry => 'Retry';

  @override
  String errorSavingNote(String error) {
    return 'Помилка збереження: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'Помилка видалення: $error';
  }

  @override
  String get sortBy => 'Сортувати за';

  @override
  String get dateNewestFirst => 'Дата (спочатку нові)';

  @override
  String get dateOldestFirst => 'Дата (спочатку старі)';

  @override
  String get titleAZ => 'Назва (А-Я)';

  @override
  String get titleZA => 'Назва (Я-А)';

  @override
  String get showTags => 'Показувати теги';

  @override
  String get showNotePreviews => 'Показувати попередній перегляд';

  @override
  String get alternatingRowColors => 'Чергування кольорів рядків';

  @override
  String get animateAddButton => 'Анімація кнопки додавання';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(Без назви)';

  @override
  String get today => 'Сьогодні';

  @override
  String get language => 'Мова';

  @override
  String get accentColor => 'Колір акценту';

  @override
  String get systemDefault => 'Системна за замовчуванням';

  @override
  String get emptyNoteDiscarded => 'Порожню нотатку відхилено';

  @override
  String get folderAlreadyExists => 'A folder with this name already exists';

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
  String get saveFailed => 'Не вдалося зберегти зміни. Спробуйте ще раз.';

  @override
  String startupError(String error) {
    return 'Помилка запуску Fox.\n\nСпробуйте очистити дані додатку або перевстановити.\n\nПомилка: $error';
  }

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
    return 'Exported $count notes';
  }

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get importNotes => 'Import notes';

  @override
  String get importNotesSubtitle => 'Merge a Fox backup (.zip or .json)';

  @override
  String get importFolder => 'Import Markdown folder';

  @override
  String get importFolderSubtitle => 'One note per .md or .txt file';

  @override
  String get importInProgress => 'Importing...';

  @override
  String importSummary(int added, int updated, int skipped) {
    return 'Import finished: $added added, $updated updated, $skipped skipped';
  }

  @override
  String get importBackupSaved =>
      'A backup of your library was saved before importing.';

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get clearSearch => 'Clear search';

  @override
  String get addFolder => 'Add folder';

  @override
  String get folderActions => 'Folder actions';

  @override
  String get noColour => 'No colour';

  @override
  String get saveNote => 'Save note';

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
}
