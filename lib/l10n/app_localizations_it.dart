// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get appTitle => 'Fox';

  @override
  String get search => 'Cerca...';

  @override
  String get searchNotes => 'Search notes';

  @override
  String get addNote => 'Add note';

  @override
  String get folderFilter => 'Folder filter';

  @override
  String get noNotesYet => 'Nessuna nota ancora...';

  @override
  String get noNotesMatchSearch => 'Nessuna nota corrisponde alla ricerca.';

  @override
  String get folders => 'Cartelle';

  @override
  String get viewOptions => 'Opzioni di visualizzazione';

  @override
  String get toggleTheme => 'Cambia tema';

  @override
  String get clearFolderFilter => 'Rimuovi filtro cartella';

  @override
  String get unfiled => 'Non archiviato';

  @override
  String get unknown => 'Sconosciuto';

  @override
  String get allNotes => 'Tutte le note';

  @override
  String get newFolderName => 'Nome nuova cartella...';

  @override
  String get renameFolder => 'Rinomina cartella';

  @override
  String get folderName => 'Nome cartella';

  @override
  String get deleteFolder => 'Eliminare cartella?';

  @override
  String get deleteFolderMessage =>
      'Le note in questa cartella non verranno eliminate, diventeranno non archiviate.';

  @override
  String get rename => 'Rinomina';

  @override
  String get delete => 'Elimina';

  @override
  String get cancel => 'Annulla';

  @override
  String get close => 'Chiudi';

  @override
  String get deleteNote => 'Eliminare nota?';

  @override
  String get deleteNoteMessage => 'Sei sicuro di voler eliminare questa nota?';

  @override
  String get noteDeleted => 'Nota eliminata';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String errorDeletingFolder(String error) {
    return 'Error deleting folder: $error';
  }

  @override
  String get undo => 'Annulla';

  @override
  String get noteMoved => 'Note moved';

  @override
  String get subfolder => 'Subfolder';

  @override
  String get create => 'Create';

  @override
  String get noteTitle => 'Titolo della nota...';

  @override
  String get back => 'Indietro';

  @override
  String get folder => 'Cartella';

  @override
  String get tags => 'Tag';

  @override
  String get noteColour => 'Colore nota';

  @override
  String get hideFormattingToolbar => 'Nascondi barra di formattazione';

  @override
  String get showFormattingToolbar => 'Mostra barra di formattazione';

  @override
  String get unpin => 'Sblocca';

  @override
  String get pin => 'Fissa';

  @override
  String get startTyping => 'Inizia a scrivere...';

  @override
  String get manageTags => 'Gestisci tag';

  @override
  String get newTag => 'Nuovo tag...';

  @override
  String get moveToFolder => 'Sposta in cartella';

  @override
  String get noFolder => 'Nessuna cartella';

  @override
  String get note => 'Nota';

  @override
  String get noteCannotBeEmpty => 'La nota non può essere vuota';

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
  String get savingTitleOnly => 'Salvataggio nota con solo titolo';

  @override
  String get saved => 'Saved';

  @override
  String get retry => 'Retry';

  @override
  String errorSavingNote(String error) {
    return 'Errore nel salvataggio: $error';
  }

  @override
  String errorDeletingNote(String error) {
    return 'Errore nell\'eliminazione: $error';
  }

  @override
  String get sortBy => 'Ordina per';

  @override
  String get dateNewestFirst => 'Data (più recente)';

  @override
  String get dateOldestFirst => 'Data (più vecchia)';

  @override
  String get titleAZ => 'Titolo (A-Z)';

  @override
  String get titleZA => 'Titolo (Z-A)';

  @override
  String get showTags => 'Mostra tag';

  @override
  String get showNotePreviews => 'Mostra anteprime';

  @override
  String get alternatingRowColors => 'Colori riga alternati';

  @override
  String get animateAddButton => 'Anima pulsante aggiungi';

  @override
  String checklistProgress(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get untitled => '(Senza titolo)';

  @override
  String get today => 'Oggi';

  @override
  String get language => 'Lingua';

  @override
  String get accentColor => 'Colore di evidenziazione';

  @override
  String get systemDefault => 'Predefinito di sistema';

  @override
  String get emptyNoteDiscarded => 'Nota vuota scartata';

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
  String get saveFailed => 'Impossibile salvare le modifiche. Riprova.';

  @override
  String startupError(String error) {
    return 'Qualcosa è andato storto all\'avvio di Fox.\n\nProva a cancellare i dati dell\'app o reinstallarla.\n\nErrore: $error';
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
