import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_scope.dart';
import '../../../domain/recipe_text_parser.dart';
import '../../../domain/text_layout.dart';
import '../../../widgets/dialogs.dart';
import '../../../widgets/editor_sheet.dart';
import '../../../widgets/feedback.dart';
import '../../../widgets/surface_group.dart';
import '../../common/stores.dart';
import '../recipe_editor_sheet.dart';
import 'recipe_image_reader.dart';

/// Wege, ein Rezept anzulegen.
enum _AddChoice { scan, manual, image, text }

/// Auswahl „Rezept hinzufügen“, einheitlich für jeden Weg zu einem neuen
/// Rezept: Kochbuchseite scannen, neu eingeben, aus Foto oder Screenshot
/// übernehmen oder Text einfügen. Scan und Foto erscheinen nur, wenn das
/// Gerät sie anbietet (Texterkennung bzw. Dokumentenscanner).
///
/// [folderId] und [favorite] belegen das neue Rezept vor, gleich welcher
/// Weg gewählt wird (z. B. beim Anlegen aus einer Ordnerseite).
Future<void> showAddRecipeOptions(
  BuildContext context, {
  required Stores stores,
  String? folderId,
  bool favorite = false,
}) async {
  final sources = await AppScope.of(context).recipeImageReader
      .availableSources();
  if (!context.mounted) return;
  final choice = await showOptionsSheet<_AddChoice>(
    context,
    title: 'Rezept hinzufügen',
    options: [
      if (sources.contains(RecipeImageSource.documentScan))
        const SheetOption(
          value: _AddChoice.scan,
          label: 'Kochbuchseite scannen',
          subtitle: 'Mit der Kamera, auch mehrere Seiten',
          icon: Icons.document_scanner_rounded,
        ),
      const SheetOption(
        value: _AddChoice.manual,
        label: 'Neues Rezept',
        icon: Icons.edit_note_rounded,
      ),
      if (sources.contains(RecipeImageSource.photoLibrary))
        const SheetOption(
          value: _AddChoice.image,
          label: 'Aus Foto oder Screenshot',
          subtitle: 'Bis zu 4 Bilder, Text wird auf dem iPhone erkannt',
          icon: Icons.photo_library_rounded,
        ),
      const SheetOption(
        value: _AddChoice.text,
        label: 'Text einfügen',
        subtitle: 'z. B. aus einer Nachricht oder Notiz',
        icon: Icons.content_paste_rounded,
      ),
    ],
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _AddChoice.scan:
      await importRecipeFromImages(
        context,
        stores: stores,
        source: RecipeImageSource.documentScan,
        folderId: folderId,
        favorite: favorite,
      );
    case _AddChoice.manual:
      await showRecipeEditor(
        context,
        stores: stores,
        folderId: folderId,
        favorite: favorite,
      );
    case _AddChoice.image:
      await importRecipeFromImages(
        context,
        stores: stores,
        source: RecipeImageSource.photoLibrary,
        folderId: folderId,
        favorite: favorite,
      );
    case _AddChoice.text:
      await importRecipeFromText(
        context,
        stores: stores,
        folderId: folderId,
        favorite: favorite,
      );
  }
}

/// Übernimmt ein Rezept aus Bildern oder gescannten Seiten: auswählen bzw.
/// scannen, Text erkennen, ordnen, zuordnen und im Editor zur Prüfung
/// öffnen. Die temporären Bilddateien werden danach immer gelöscht.
/// [folderId] und [favorite] belegen das neue Rezept vor.
Future<void> importRecipeFromImages(
  BuildContext context, {
  required Stores stores,
  required RecipeImageSource source,
  String? folderId,
  bool favorite = false,
}) async {
  final reader = AppScope.of(context).recipeImageReader;
  final scan = source == RecipeImageSource.documentScan;
  final PickedImages picked;
  try {
    picked = await reader.pickImages(source);
  } on CameraAccessDeniedException {
    if (context.mounted) {
      showMessage(
        context,
        'Erlaube FoodLog in den Einstellungen den Zugriff auf die Kamera, '
        'um Kochbuchseiten zu scannen.',
      );
    }
    return;
  } on Object catch (error) {
    if (context.mounted) {
      showFailure(
        context,
        scan
            ? 'Der Scan konnte nicht übernommen werden. Bitte versuche es '
                  'noch einmal.'
            : 'Die Bilder konnten nicht geöffnet werden. Bitte versuche es '
                  'noch einmal.',
        error: error,
      );
    }
    return;
  }
  final paths = picked.paths;
  if (paths.isEmpty) return;
  try {
    if (!context.mounted) return;
    final pages = await _withProgress(context, () async {
      return [for (final path in paths) await reader.recognizeText(path)];
    });
    if (!context.mounted) return;
    final draft = RecipeTextParser.parse(TextLayout.joinPages(pages));
    if (draft.isEmpty) {
      showMessage(context, switch ((scan, paths.length)) {
        (true, 1) => 'Auf der Seite wurde kein Text erkannt.',
        (true, _) => 'Auf den Seiten wurde kein Text erkannt.',
        (false, 1) => 'Auf dem Bild wurde kein Text erkannt.',
        (false, _) => 'Auf den Bildern wurde kein Text erkannt.',
      });
      return;
    }
    final omitted = picked.omittedPages;
    await showRecipeEditor(
      context,
      stores: stores,
      folderId: folderId,
      favorite: favorite,
      draft: draft,
      sourceImage: paths.first,
      importNotice: omitted > 0
          ? 'Ausgewertet wurden die ersten ${paths.length} von '
                '${paths.length + omitted} Seiten.'
          : null,
    );
  } on Object catch (error) {
    if (context.mounted) {
      showFailure(
        context,
        scan
            ? 'Der Text konnte nicht erkannt werden. Bitte versuche es noch '
                  'einmal oder scanne die Seite erneut.'
            : 'Der Text konnte nicht erkannt werden. Bitte versuche es noch '
                  'einmal oder wähle ein schärferes Bild.',
        error: error,
      );
    }
  } finally {
    await reader.discardImages(paths);
  }
}

/// Übernimmt ein Rezept aus eingefügtem Text und öffnet den Editor zur
/// Prüfung. [folderId] und [favorite] belegen das neue Rezept vor.
Future<void> importRecipeFromText(
  BuildContext context, {
  required Stores stores,
  String? folderId,
  bool favorite = false,
}) async {
  final text = await showPasteRecipeText(context);
  if (text == null || !context.mounted) return;
  final draft = RecipeTextParser.parse(text);
  if (draft.isEmpty) {
    showMessage(context, 'Im Text wurde kein Rezept erkannt.');
    return;
  }
  await showRecipeEditor(
    context,
    stores: stores,
    folderId: folderId,
    favorite: favorite,
    draft: draft,
  );
}

/// Zeigt einen Hinweis mit Fortschrittsanzeige, solange [task] läuft.
Future<T> _withProgress<T>(
  BuildContext context,
  Future<T> Function() task,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Text wird erkannt …')),
          ],
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    navigator.pop();
  }
}

/// Sheet „Text einfügen“: großes Textfeld und Einfügen aus der
/// Zwischenablage. Liefert den Text bei „Weiter“, sonst `null`.
Future<String?> showPasteRecipeText(BuildContext context) async {
  String? result;
  final accepted = await showEditorSheet(
    context,
    builder: (_) => _PasteTextSheet(onAccept: (text) => result = text),
  );
  return accepted ? result : null;
}

class _PasteTextSheet extends StatefulWidget {
  const _PasteTextSheet({required this.onAccept});

  final ValueChanged<String> onAccept;

  @override
  State<_PasteTextSheet> createState() => _PasteTextSheetState();
}

class _PasteTextSheetState extends State<_PasteTextSheet> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _hasText => _text.text.trim().isNotEmpty;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final pasted = data?.text?.trim() ?? '';
    if (pasted.isEmpty) {
      showMessage(context, 'In der Zwischenablage ist kein Text.');
      return;
    }
    final current = _text.text.trimRight();
    setState(() {
      _text.text = current.isEmpty ? pasted : '$current\n$pasted';
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    });
  }

  @override
  Widget build(BuildContext context) {
    return EditorSheet(
      title: 'Text einfügen',
      saveLabel: 'Weiter',
      canSave: _hasText,
      hasChanges: _hasText,
      onSave: () async {
        widget.onAccept(_text.text);
        return true;
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste_rounded),
              label: const Text('Aus Zwischenablage einfügen'),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SurfaceGroup(
          children: [
            GroupTextField(
              controller: _text,
              label: 'Rezepttext',
              hint: 'Titel, Zutaten und Zubereitung',
              maxLines: null,
              minLines: 12,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
        const GroupFooter(
          'FoodLog ordnet Titel, Zutaten und Schritte zu. Der Text wird nur '
          'auf deinem iPhone ausgewertet; gespeichert wird erst, wenn du das '
          'Rezept geprüft hast.',
        ),
      ],
    );
  }
}
