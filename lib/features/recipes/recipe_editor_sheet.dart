import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../domain/metric_conversion.dart';
import '../../domain/recipe_language.dart';
import '../../domain/recipe_text_parser.dart';
import '../../domain/recipe_translation.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_group.dart';
import '../common/stores.dart';
import 'folder_selection_sheet.dart';
import 'import/recipe_translator.dart';
import 'recipe_search.dart';

/// Öffnet den Rezepteditor („Neues Rezept“ bzw. „Rezept bearbeiten“).
/// Liefert `true`, wenn gespeichert wurde.
///
/// Mit [draft] ist der Editor mit einem automatisch erkannten Rezept
/// vorbefüllt (Übernahme aus Foto oder Text); gespeichert wird erst nach
/// Prüfung. [sourceImage] ist das erste Bild der Übernahme; es kann
/// ausdrücklich als Rezeptfoto gewählt werden. [importNotice] ergänzt den
/// Hinweis oben (z. B. nicht ausgewertete Scanseiten).
Future<bool> showRecipeEditor(
  BuildContext context, {
  required Stores stores,
  Recipe? recipe,
  String? folderId,
  bool favorite = false,
  RecipeDraft? draft,
  String? sourceImage,
  String? importNotice,
}) async {
  // In dieser Sitzung kopierte Fotodateien; was nicht gespeichert wird,
  // wird danach wieder gelöscht.
  final addedPaths = <String>{};
  final usedPaths = <String>{};
  final saved = await showEditorSheet(
    context,
    builder: (_) => _RecipeEditor(
      stores: stores,
      existing: recipe,
      folderId: folderId,
      favorite: favorite,
      draft: recipe == null ? draft : null,
      sourceImage: recipe == null ? sourceImage : null,
      importNotice: importNotice,
      addedPaths: addedPaths,
      usedPaths: usedPaths,
    ),
  );
  final unused = saved ? addedPaths.difference(usedPaths) : addedPaths;
  if (unused.isNotEmpty) {
    await stores.recipes.deletePhotoFiles(unused);
  }
  return saved;
}

int _idCounter = 0;
String _newId() =>
    '${DateTime.now().microsecondsSinceEpoch}${(_idCounter++).toString().padLeft(3, '0')}';

/// Text einer übernommenen Zeile im Original und umgerechnet, nach dem
/// Übersetzen zusätzlich auf Deutsch. Beim Umschalten wird nur eine Zeile
/// getauscht, die noch unverändert eine dieser Fassungen enthält.
class _Variants {
  _Variants(this.original, this.metric, {this.isIngredient = false});

  final String original;
  final String metric;

  /// Zutatenzeile mit Menge: übersetzt wird nur der Name.
  final bool isIngredient;

  /// Übersetzte Fassungen oder `null`, solange nicht übersetzt wurde.
  String? germanOriginal;
  String? germanMetric;

  bool get isTranslated => germanOriginal != null && germanMetric != null;

  /// Text in der gewünschten Fassung; ohne Übersetzung bleibt Englisch.
  String text({required bool metric, required bool german}) {
    if (german && isTranslated) return metric ? germanMetric! : germanOriginal!;
    return metric ? this.metric : original;
  }

  /// `true`, wenn [text] eine der Fassungen ist, die Zeile also noch nicht
  /// bearbeitet wurde.
  bool contains(String text) =>
      text == original ||
      text == metric ||
      text == germanOriginal ||
      text == germanMetric;

  /// Tauscht [controller] auf die gewünschte Fassung, wenn er noch eine
  /// unveränderte Fassung enthält.
  void show(
    TextEditingController controller, {
    required bool metric,
    required bool german,
  }) {
    if (!contains(controller.text)) return;
    final target = text(metric: metric, german: german);
    if (controller.text != target) controller.text = target;
  }
}

/// Nicht zugeordnete Zeile einer Übernahme, nach dem Übersetzen auch auf
/// Deutsch.
class _UnassignedLine {
  _UnassignedLine(this.original);

  final String original;
  String? german;

  String text({required bool german}) =>
      german ? this.german ?? original : original;
}

class _IngredientDraft {
  _IngredientDraft(String text, {required this.isHeading, this.variants})
    : controller = TextEditingController(text: text);

  final String id = _newId();
  final TextEditingController controller;
  final FocusNode focusNode = FocusNode();
  final bool isHeading;

  /// Original und umgerechnete Fassung einer übernommenen Zutat.
  final _Variants? variants;

  void dispose() {
    controller.dispose();
    focusNode.dispose();
  }

  IngredientEntry? get entry {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return isHeading
        ? IngredientEntry.heading(text)
        : IngredientEntry.item(text);
  }
}

class _StepDraft {
  _StepDraft(String text, {this.photo, this.variants})
    : controller = TextEditingController(text: text);

  final String id = _newId();
  final TextEditingController controller;
  RecipePhoto? photo;

  /// Original und umgerechnete Fassung eines übernommenen Schritts.
  final _Variants? variants;
}

class _RecipeEditor extends StatefulWidget {
  const _RecipeEditor({
    required this.stores,
    required this.existing,
    required this.folderId,
    required this.favorite,
    required this.draft,
    required this.sourceImage,
    required this.importNotice,
    required this.addedPaths,
    required this.usedPaths,
  });

  final Stores stores;
  final Recipe? existing;
  final String? folderId;
  final bool favorite;
  final RecipeDraft? draft;
  final String? sourceImage;
  final String? importNotice;
  final Set<String> addedPaths;
  final Set<String> usedPaths;

  @override
  State<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<_RecipeEditor> {
  late final String _recipeId = widget.existing?.id ?? _newId();
  late final TextEditingController _title;
  late final TextEditingController _minutes;
  late final TextEditingController _yieldCount;
  late final TextEditingController _notes;
  final FocusNode _minutesFocus = FocusNode();
  final FocusNode _yieldFocus = FocusNode();
  late YieldUnit _yieldUnit;
  late List<String> _folderIds;
  late final List<_IngredientDraft> _ingredients;
  late final List<_StepDraft> _steps;
  late final List<RecipeFolder> _folders = widget.stores.recipes.getFolders();
  RecipePhoto? _cover;
  List<RecipePhoto> _extraPhotos = [];
  late final String _initialState;

  /// Erkannte Zeilen ohne sichere Zuordnung (nur bei einer Übernahme).
  late final List<_UnassignedLine> _unassigned = [
    for (final line in widget.draft?.unassigned ?? const <String>[])
      _UnassignedLine(line),
  ];
  bool _unassignedExpanded = true;

  /// Übernommenes englisches Rezept, dessen Mengen sich umrechnen lassen.
  late final bool _canConvert =
      widget.draft != null && MetricConversion.changes(widget.draft!);

  /// Mengen werden metrisch angezeigt (Standard nach der Übernahme).
  bool _metric = true;

  /// Notizen der Übernahme im Original und umgerechnet.
  _Variants? _notesVariants;

  /// Titel der Übernahme (für die Übersetzung).
  _Variants? _titleVariants;

  /// Übernommenes englisches Rezept, das sich übersetzen lässt.
  late final bool _isEnglish = widget.draft?.language == RecipeLanguage.english;

  /// Übersetzung auf dem Gerät möglich (wird beim Öffnen geprüft).
  bool _canTranslate = false;

  /// Texte werden auf Deutsch angezeigt.
  bool _german = false;

  /// Die Übersetzung liegt vor (dann wechselt „Ins Deutsche übersetzen“
  /// ohne neuen Auftrag).
  bool _translated = false;

  @override
  void initState() {
    super.initState();
    final recipe = widget.existing;
    final original = widget.draft;
    final draft = original != null && _canConvert
        ? MetricConversion.apply(original)
        : original;
    final minutes = recipe?.minutes ?? draft?.minutes ?? 0;
    _title = TextEditingController(text: recipe?.title ?? draft?.title ?? '');
    _minutes = TextEditingController(text: minutes <= 0 ? '' : '$minutes');
    _yieldCount = TextEditingController(
      text: '${recipe?.yieldCount ?? draft?.yieldCount ?? 2}',
    );
    _notes = TextEditingController(
      text: recipe?.description ?? draft?.notes ?? '',
    );
    _yieldUnit = recipe?.yieldUnit ?? draft?.yieldUnit ?? YieldUnit.portions;
    _folderIds = [
      ...?recipe?.folderIds,
      if (recipe == null && widget.folderId != null) widget.folderId!,
    ];
    _ingredients = [
      for (final (index, entry)
          in (recipe?.ingredients ??
                  draft?.ingredients ??
                  const <IngredientEntry>[])
              .indexed)
        _IngredientDraft(
          entry.text,
          isHeading: entry.isHeading,
          variants: recipe == null && original != null
              ? _Variants(
                  original.ingredients[index].text,
                  entry.text,
                  isIngredient: !entry.isHeading,
                )
              : null,
        ),
    ];
    if (_ingredients.isEmpty) {
      _ingredients.add(_IngredientDraft('', isHeading: false));
    }
    final photos = recipe == null
        ? <RecipePhoto>[]
        : widget.stores.recipes.getPhotos(recipe.id);
    _cover = photos.where((photo) => photo.isCover).firstOrNull;
    _extraPhotos = photos.where((photo) => photo.stepIndex == null).toList();
    _steps = [
      for (final (index, text)
          in (recipe?.steps ?? draft?.steps ?? const <String>[]).indexed)
        _StepDraft(
          text,
          photo: photos.where((photo) => photo.stepIndex == index).firstOrNull,
          variants: recipe == null && original != null
              ? _Variants(original.steps[index], text)
              : null,
        ),
    ];
    if (recipe == null && original != null) {
      _notesVariants = _Variants(original.notes, draft!.notes);
      _titleVariants = _Variants(original.title, original.title);
    }
    if (_steps.isEmpty) _steps.add(_StepDraft(''));
    // Ein übernommenes Rezept gilt von Anfang an als Änderung: Abbrechen
    // fragt nach, damit die Erkennung nicht versehentlich verloren geht.
    _initialState = draft == null ? _snapshot() : '';
    if (recipe == null && _isEnglish) _checkTranslation();
  }

  Future<void> _checkTranslation() async {
    final available = await AppScope.of(context).recipeTranslator.isAvailable();
    if (mounted && available) setState(() => _canTranslate = true);
  }

  /// Übernommene Felder mit ihren Fassungen.
  Iterable<(_Variants, TextEditingController)> get _importedFields sync* {
    if (_titleVariants case final variants?) yield (variants, _title);
    for (final item in _ingredients) {
      if (item.variants case final variants?) yield (variants, item.controller);
    }
    for (final step in _steps) {
      if (step.variants case final variants?) yield (variants, step.controller);
    }
    if (_notesVariants case final variants?) yield (variants, _notes);
  }

  /// Zeigt alle unveränderten übernommenen Texte in der gewählten Fassung
  /// (Mengen umgerechnet oder Original, Deutsch oder Englisch). Zeilen, die
  /// schon bearbeitet wurden, bleiben, wie sie sind.
  void _showVariants() {
    for (final (variants, controller) in _importedFields) {
      variants.show(controller, metric: _metric, german: _german);
    }
  }

  /// Schaltet die übernommenen Mengen zwischen umgerechnet und Original
  /// um.
  void _setMetric(bool metric) {
    setState(() {
      _metric = metric;
      _showVariants();
    });
  }

  /// Übersetzt Titel, Zutaten (nur die Namen, Mengen bleiben),
  /// Zwischenüberschriften, Schritte, Notizen und nicht zugeordnete Zeilen
  /// ins Deutsche – beide Fassungen, damit „Mengen umrechnen“ weiter
  /// funktioniert. Bereits bearbeitete Zeilen bleiben unverändert.
  Future<void> _translate() async {
    if (_translated) {
      setState(() {
        _german = true;
        _showVariants();
      });
      return;
    }
    final translator = AppScope.of(context).recipeTranslator;
    final pending = [
      for (final (variants, controller) in _importedFields)
        if (variants.contains(controller.text)) variants,
    ];
    final batch = TranslationBatch();
    for (final variants in pending) {
      if (variants.isIngredient) {
        batch
          ..addIngredient(variants.original)
          ..addIngredient(variants.metric);
      } else {
        batch
          ..add(variants.original)
          ..add(variants.metric);
      }
    }
    for (final line in _unassigned) {
      batch.add(line.original);
    }

    final List<String> results;
    try {
      results = await _withTranslationProgress(
        () => translator.translate(batch.texts),
        onCancel: translator.cancel,
      );
    } on RecipeTranslationException catch (error) {
      if (!mounted) return;
      switch (error.failure) {
        case TranslationFailure.cancelled:
          break;
        case TranslationFailure.unsupported:
          setState(() => _canTranslate = false);
          showMessage(
            context,
            'Die Übersetzung ist auf diesem Gerät nicht verfügbar.',
          );
        case TranslationFailure.failed:
          showFailure(
            context,
            'Das Rezept konnte nicht übersetzt werden. Bitte versuche es noch '
            'einmal.',
            error: error,
          );
      }
      return;
    }
    if (!mounted) return;
    if (!batch.resolve(results)) {
      showFailure(
        context,
        'Das Rezept konnte nicht übersetzt werden. Bitte versuche es noch '
        'einmal.',
      );
      return;
    }
    setState(() {
      for (final variants in pending) {
        String translate(String text) => variants.isIngredient
            ? batch.translateIngredient(text)
            : batch.translate(text);
        variants
          ..germanOriginal = translate(variants.original)
          ..germanMetric = translate(variants.metric);
      }
      for (final line in _unassigned) {
        line.german = batch.translate(line.original);
      }
      _translated = true;
      _german = true;
      _showVariants();
    });
  }

  /// Zurück zur englischen Fassung (solange nicht gespeichert ist).
  void _showOriginal() {
    setState(() {
      _german = false;
      _showVariants();
    });
  }

  /// Zeigt „Wird übersetzt …“ mit „Abbrechen“, solange [task] läuft.
  /// „Abbrechen“ schließt den Hinweis sofort und ruft [onCancel] auf; die
  /// Übersetzung endet dann als abgebrochen.
  Future<T> _withTranslationProgress<T>(
    Future<T> Function() task, {
    required Future<void> Function() onCancel,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    var open = true;
    var cancelled = false;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: const Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              SizedBox(width: 16),
              Expanded(child: Text('Wird übersetzt …')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (!open) return;
                open = false;
                cancelled = true;
                navigator.pop();
                onCancel();
              },
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      ),
    );
    try {
      final result = await task();
      if (cancelled) {
        throw const RecipeTranslationException(TranslationFailure.cancelled);
      }
      return result;
    } finally {
      if (open) {
        open = false;
        navigator.pop();
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _minutes.dispose();
    _yieldCount.dispose();
    _notes.dispose();
    _minutesFocus.dispose();
    _yieldFocus.dispose();
    for (final item in _ingredients) {
      item.dispose();
    }
    for (final step in _steps) {
      step.controller.dispose();
    }
    super.dispose();
  }

  /// Vergleichbarer Stand aller Eingaben für „Änderungen verwerfen?“.
  String _snapshot() => [
    _title.text.trim(),
    _minutes.text.trim(),
    _yieldCount.text.trim(),
    _yieldUnit.name,
    _notes.text.trim(),
    _folderIds.join(','),
    _cover?.path ?? '',
    for (final item in _ingredients)
      '${item.isHeading ? '#' : ''}${item.controller.text.trim()}',
    for (final step in _steps)
      '${step.controller.text.trim()}|${step.photo?.path ?? ''}',
  ].join('\n');

  bool get _hasChanges => _snapshot() != _initialState;

  bool get _canSave => _title.text.trim().isNotEmpty;

  void _changed() => setState(() {});

  static const String _removePhoto = 'remove';
  static const String _sourcePhoto = 'source';

  /// Fragt nach der Quelle; liefert [ImageSource], [_removePhoto] oder
  /// [_sourcePhoto] (erstes Bild der Übernahme, nur beim Titelbild).
  Future<Object?> _askPhotoSource({
    required bool existing,
    bool offerSource = false,
  }) {
    return showOptionsSheet<Object>(
      context,
      title: 'Foto',
      options: [
        if (offerSource)
          const SheetOption(
            value: _sourcePhoto,
            label: 'Erstes Bild der Übernahme',
            icon: Icons.image_rounded,
          ),
        const SheetOption(
          value: ImageSource.camera,
          label: 'Foto aufnehmen',
          icon: Icons.photo_camera_rounded,
        ),
        const SheetOption(
          value: ImageSource.gallery,
          label: 'Aus Fotos wählen',
          icon: Icons.photo_library_rounded,
        ),
        if (existing)
          const SheetOption(
            value: _removePhoto,
            label: 'Foto entfernen',
            icon: Icons.delete_outline_rounded,
            destructive: true,
          ),
      ],
    );
  }

  Future<RecipePhoto?> _importPhoto(Object source, int stepIndex) async {
    try {
      final String sourcePath;
      if (source is ImageSource) {
        // Fotos werden ohne Metadaten (z. B. Aufnahmeort) übernommen und
        // als Kopie im App-Ordner gespeichert.
        final picked = await ImagePicker().pickImage(
          source: source,
          imageQuality: 82,
          maxWidth: 1800,
          requestFullMetadata: false,
        );
        if (picked == null) return null;
        sourcePath = picked.path;
      } else {
        // Erstes Bild der Übernahme, nur auf ausdrücklichen Wunsch.
        sourcePath = widget.sourceImage!;
      }
      final photoId = _newId();
      final path = await widget.stores.recipes.importPhoto(sourcePath, photoId);
      widget.addedPaths.add(path);
      return RecipePhoto(
        id: photoId,
        recipeId: _recipeId,
        path: path,
        stepIndex: stepIndex,
        position: 0,
      );
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          'Das Foto konnte nicht übernommen werden. Bitte versuche es noch '
          'einmal.',
          error: error,
        );
      }
      return null;
    }
  }

  Future<void> _editCover() async {
    final source = await _askPhotoSource(
      existing: _cover != null,
      offerSource: widget.sourceImage != null,
    );
    if (source == null || !mounted) return;
    if (source == _removePhoto) {
      setState(() => _cover = null);
      return;
    }
    final photo = await _importPhoto(source, RecipePhoto.coverStepIndex);
    if (photo != null && mounted) setState(() => _cover = photo);
  }

  Future<void> _editStepPhoto(_StepDraft step) async {
    final source = await _askPhotoSource(existing: step.photo != null);
    if (source == null || !mounted) return;
    if (source == _removePhoto) {
      setState(() => step.photo = null);
      return;
    }
    final photo = await _importPhoto(source, 0);
    if (photo != null && mounted) setState(() => step.photo = photo);
  }

  Future<void> _chooseFolder() async {
    final selection = await showFolderSelection(
      context,
      folders: _folders,
      selected: _folderIds,
    );
    if (selection == null || !mounted) return;
    setState(() => _folderIds = selection);
  }

  String get _folderLabel {
    final names = [
      for (final id in _folderIds)
        if (_folders.where((item) => item.id == id).firstOrNull
            case final folder?)
          RecipeSearch.folderPath(folder, _folders),
    ];
    return names.isEmpty ? 'Kein Ordner' : names.join(', ');
  }

  void _addIngredient({required bool heading}) {
    setState(() => _ingredients.add(_IngredientDraft('', isHeading: heading)));
  }

  void _removeIngredient(_IngredientDraft item) {
    setState(() => _ingredients.remove(item));
    item.dispose();
  }

  void _removeStep(_StepDraft step) {
    setState(() => _steps.remove(step));
    step.controller.dispose();
  }

  /// Verschiebt einen Eintrag von [from] an die Stelle [to] (Index nach dem
  /// Verschieben). Schrittfotos hängen am Schritt und wandern mit; ihr
  /// Index ergibt sich erst beim Speichern aus der Reihenfolge.
  void _move<T>(List<T> list, int from, int to) {
    if (from == to || to < 0 || to >= list.length) return;
    setState(() => list.insert(to, list.removeAt(from)));
  }

  /// VoiceOver-Aktionen „Nach oben“ und „Nach unten“, weil Ziehen mit
  /// VoiceOver mühsam ist.
  Map<CustomSemanticsAction, VoidCallback> _moveActions<T>(
    List<T> list,
    int index,
  ) => {
    if (index > 0)
      const CustomSemanticsAction(label: 'Nach oben'): () =>
          _move(list, index, index - 1),
    if (index < list.length - 1)
      const CustomSemanticsAction(label: 'Nach unten'): () =>
          _move(list, index, index + 1),
  };

  /// Übernimmt eine nicht zugeordnete Zeile als Zutat, Schritt oder Notiz
  /// oder verwirft sie.
  Future<void> _assignLine(_UnassignedLine entry) async {
    final target = await showOptionsSheet<_LineTarget>(
      context,
      title: 'Zeile übernehmen',
      options: const [
        SheetOption(
          value: _LineTarget.ingredient,
          label: 'Als Zutat',
          icon: Icons.add_rounded,
        ),
        SheetOption(
          value: _LineTarget.step,
          label: 'Als Schritt',
          icon: Icons.format_list_numbered_rounded,
        ),
        SheetOption(
          value: _LineTarget.notes,
          label: 'Zu den Notizen',
          icon: Icons.notes_rounded,
        ),
        SheetOption(
          value: _LineTarget.discard,
          label: 'Verwerfen',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (target == null || !mounted) return;
    final line = entry.text(german: _german);
    setState(() {
      _unassigned.remove(entry);
      switch (target) {
        case _LineTarget.ingredient:
          final empty = _ingredients.where(
            (item) => !item.isHeading && item.controller.text.trim().isEmpty,
          );
          if (empty.isNotEmpty) {
            empty.first.controller.text = line;
          } else {
            _ingredients.add(_IngredientDraft(line, isHeading: false));
          }
        case _LineTarget.step:
          final empty = _steps.where(
            (step) => step.controller.text.trim().isEmpty,
          );
          if (empty.isNotEmpty) {
            empty.first.controller.text = line;
          } else {
            _steps.add(_StepDraft(line));
          }
        case _LineTarget.notes:
          final notes = _notes.text.trim();
          _notes.text = notes.isEmpty ? line : '$notes\n$line';
        case _LineTarget.discard:
          break;
      }
    });
  }

  Future<bool> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) return false;
    final existing = widget.existing;
    final steps = [
      for (final step in _steps)
        if (step.controller.text.trim().isNotEmpty) step,
    ];
    final recipe = Recipe(
      id: _recipeId,
      title: title,
      description: _notes.text.trim(),
      ingredients: [for (final item in _ingredients) ?item.entry],
      steps: [for (final step in steps) step.controller.text.trim()],
      minutes: int.tryParse(_minutes.text.trim()) ?? 0,
      yieldCount: (int.tryParse(_yieldCount.text.trim()) ?? 1).clamp(1, 999),
      yieldUnit: _yieldUnit,
      folderIds: _folderIds,
      favorite: existing?.favorite ?? widget.favorite,
    );
    final photos = [
      if (_cover case final cover?)
        RecipePhoto(
          id: cover.id,
          recipeId: _recipeId,
          path: cover.path,
          stepIndex: RecipePhoto.coverStepIndex,
          position: 0,
        ),
      for (final (index, step) in steps.indexed)
        if (step.photo case final photo?)
          RecipePhoto(
            id: photo.id,
            recipeId: _recipeId,
            path: photo.path,
            stepIndex: index,
            position: 0,
          ),
      ..._extraPhotos,
    ];
    try {
      await widget.stores.recipes.saveRecipeWithPhotos(recipe, photos);
      widget.usedPaths.addAll(photos.map((photo) => photo.path));
      if (mounted) {
        await AppScope.of(context).settings.noteRecipeChanged(recipe.id);
      }
      return true;
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          saveFailedFor('Das Rezept', form: true),
          error: error,
        );
      }
      return false;
    }
  }

  /// Einklappbarer Bereich „Nicht zugeordnet“ mit den unsicheren Zeilen.
  List<Widget> _unassignedSection() {
    final colors = FoodLogColors.of(context);
    final count = _unassigned.length;
    return [
      GroupSectionTitle(
        title: 'Nicht zugeordnet',
        trailing: Semantics(
          button: true,
          label: _unassignedExpanded
              ? 'Nicht zugeordnet einklappen'
              : 'Nicht zugeordnet ausklappen',
          excludeSemantics: true,
          child: TextButton.icon(
            onPressed: () =>
                setState(() => _unassignedExpanded = !_unassignedExpanded),
            iconAlignment: IconAlignment.end,
            icon: Icon(
              _unassignedExpanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
            ),
            label: Text(count == 1 ? '1 Zeile' : '$count Zeilen'),
          ),
        ),
      ),
      if (_unassignedExpanded) ...[
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            for (final entry in _unassigned)
              GroupRow(
                title: entry.text(german: _german),
                titleStyle: Theme.of(context).textTheme.bodyLarge,
                trailing: Icon(
                  Icons.more_horiz_rounded,
                  color: colors.inkSecondary,
                ),
                showChevron: false,
                semanticLabel:
                    '${entry.text(german: _german)}. Zum Übernehmen tippen.',
                onTap: () => _assignLine(entry),
              ),
          ],
        ),
        const GroupFooter(
          'Tippe auf eine Zeile, um sie als Zutat, Schritt oder Notiz zu '
          'übernehmen. Nicht übernommene Zeilen werden nicht gespeichert.',
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    return EditorSheet(
      title: widget.existing == null ? 'Neues Rezept' : 'Rezept bearbeiten',
      canSave: _canSave,
      hasChanges: _hasChanges,
      onSave: _save,
      children: [
        if (widget.draft != null)
          _ImportBanner(
            unassigned: _unassigned.length,
            notice: widget.importNotice,
            details: [
              if (_isEnglish)
                _german
                    ? 'Ins Deutsche übersetzt – bitte prüfen.'
                    : 'Englisches Rezept erkannt.',
              if (_canConvert)
                _metric
                    ? 'Mengen in g/ml umgerechnet.'
                    : 'Mengen wie im Original.',
            ],
            actions: [
              if (_canConvert)
                _BannerSwitch(
                  label: 'Mengen umrechnen',
                  value: _metric,
                  onChanged: _setMetric,
                ),
              if (_isEnglish && _german)
                _BannerAction(
                  icon: Icons.undo_rounded,
                  label: 'Original anzeigen',
                  onTap: _showOriginal,
                )
              else if (_isEnglish && (_canTranslate || _translated))
                _BannerAction(
                  icon: Icons.translate_rounded,
                  label: 'Ins Deutsche übersetzen',
                  onTap: _translate,
                ),
            ],
          ),
        const SizedBox(height: 8),
        _CoverPicker(
          photo: _cover == null
              ? null
              : widget.stores.recipes.photoFile(_cover!).path,
          onTap: _editCover,
        ),
        const SizedBox(height: 8),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            GroupTextField(
              controller: _title,
              label: 'Titel',
              hint: 'z. B. Gemüsecurry',
              // Nur beim neuen Rezept sofort tippen; beim Bearbeiten und
              // beim Prüfen einer Übernahme bleibt die Tastatur zu, bis ein
              // Feld angetippt wird.
              autofocus: widget.existing == null && widget.draft == null,
              nextFocus: _minutesFocus,
              onChanged: (_) => _changed(),
            ),
            GroupRow(
              title: 'Ordner',
              value: _folderLabel,
              onTap: _chooseFolder,
              minHeight: 52,
            ),
            GroupTextField(
              controller: _minutes,
              focusNode: _minutesFocus,
              nextFocus: _yieldFocus,
              label: 'Zubereitungszeit (Min.)',
              keyboardType: TextInputType.number,
              onChanged: (_) => _changed(),
            ),
          ],
        ),
        const GroupSectionTitle(title: 'Ergibt'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            GroupTextField(
              controller: _yieldCount,
              focusNode: _yieldFocus,
              nextFocus: _ingredients.firstOrNull?.focusNode,
              label: 'Menge',
              keyboardType: TextInputType.number,
              onChanged: (_) => _changed(),
            ),
            YieldUnitPicker(
              selected: _yieldUnit,
              onChanged: (unit) => setState(() => _yieldUnit = unit),
            ),
          ],
        ),
        const GroupSectionTitle(title: 'Zutaten'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) => _move(_ingredients, from, to),
              children: [
                for (final (index, item) in _ingredients.indexed)
                  Dismissible(
                    key: ValueKey(item.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: colors.error,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: colors.onError,
                      ),
                    ),
                    onDismissed: (_) => _removeIngredient(item),
                    child: Material(
                      color: colors.surface,
                      child: Column(
                        children: [
                          if (index > 0) const Divider(indent: 16, height: 1),
                          Row(
                            children: [
                              Expanded(
                                child: GroupTextField(
                                  controller: item.controller,
                                  focusNode: item.focusNode,
                                  // Weiter zur nächsten Zutat; die letzte
                                  // schließt die Tastatur.
                                  nextFocus: index + 1 < _ingredients.length
                                      ? _ingredients[index + 1].focusNode
                                      : null,
                                  label: item.isHeading
                                      ? 'Zwischenüberschrift'
                                      : 'Zutat',
                                  hint: item.isHeading
                                      ? 'z. B. Für den Teig'
                                      : 'z. B. 250 g Mehl',
                                  style: item.isHeading
                                      ? theme.textTheme.titleSmall
                                      : null,
                                  onChanged: (_) => _changed(),
                                ),
                              ),
                              Semantics(
                                customSemanticsActions: {
                                  const CustomSemanticsAction(
                                    label: 'Löschen',
                                  ): () =>
                                      _removeIngredient(item),
                                  ..._moveActions(_ingredients, index),
                                },
                                child: _DragHandle(index: index),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => _addIngredient(heading: false),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Zutat hinzufügen'),
              ),
              TextButton.icon(
                onPressed: () => _addIngredient(heading: true),
                icon: const Icon(Icons.title_rounded),
                label: const Text('Zwischenüberschrift hinzufügen'),
              ),
            ],
          ),
        ),
        const GroupSectionTitle(title: 'Zubereitung'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) => _move(_steps, from, to),
              children: [
                for (final (index, step) in _steps.indexed)
                  Dismissible(
                    key: ValueKey(step.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: colors.error,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: colors.onError,
                      ),
                    ),
                    onDismissed: (_) => _removeStep(step),
                    child: Semantics(
                      customSemanticsActions: {
                        const CustomSemanticsAction(
                          label: 'Schritt löschen',
                        ): () =>
                            _removeStep(step),
                        ..._moveActions(_steps, index),
                      },
                      child: Material(
                        color: colors.surface,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (index > 0) const Divider(indent: 16, height: 1),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: GroupTextField(
                                    controller: step.controller,
                                    label: 'Schritt ${index + 1}',
                                    maxLines: null,
                                    minLines: 2,
                                    onChanged: (_) => _changed(),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: _DragHandle(index: index),
                                ),
                                const SizedBox(width: 4),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Row(
                                children: [
                                  if (step.photo case final photo?)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          FoodLogRadius.s,
                                        ),
                                        child: Image.file(
                                          widget.stores.recipes.photoFile(
                                            photo,
                                          ),
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                          cacheWidth: 132,
                                          errorBuilder: (_, _, _) =>
                                              const SizedBox(
                                                width: 44,
                                                height: 44,
                                              ),
                                        ),
                                      ),
                                    ),
                                  TextButton.icon(
                                    onPressed: () => _editStepPhoto(step),
                                    icon: const Icon(Icons.add_a_photo_rounded),
                                    label: Text(
                                      step.photo == null
                                          ? 'Schrittfoto'
                                          : 'Foto ändern',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _steps.add(_StepDraft(''))),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Schritt hinzufügen'),
            ),
          ),
        ),
        if (_unassigned.isNotEmpty) ..._unassignedSection(),
        const GroupSectionTitle(title: 'Notizen'),
        SurfaceGroup(
          children: [
            GroupTextField(
              controller: _notes,
              label: 'Notizen',
              hint: 'z. B. passt gut zu Reis',
              maxLines: null,
              minLines: 3,
              onChanged: (_) => _changed(),
            ),
          ],
        ),
        if (widget.existing == null)
          const GroupFooter('Pflichtfeld ist nur der Titel.'),
      ],
    );
  }
}

/// Ziel einer nicht zugeordneten Zeile.
enum _LineTarget { ingredient, step, notes, discard }

/// Hinweis oben im Editor nach einer automatischen Übernahme. Unter dem
/// Text ist Platz für Aktionen zur Übernahme (z. B. „Mengen umrechnen“).
class _ImportBanner extends StatelessWidget {
  const _ImportBanner({
    required this.unassigned,
    required this.notice,
    this.details = const [],
    this.actions = const [],
  });

  final int unassigned;

  /// Zusätzlicher Hinweis der Übernahme oder `null`.
  final String? notice;

  /// Weitere Hinweise zur Übernahme (Sprache, umgerechnete Mengen).
  final List<String> details;

  /// Aktionen unter dem Text, untereinander.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final detail = switch (unassigned) {
      0 => null,
      1 => '1 Zeile steht unten unter „Nicht zugeordnet“.',
      _ => '$unassigned Zeilen stehen unten unter „Nicht zugeordnet“.',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.primarySoft,
            borderRadius: BorderRadius.circular(FoodLogRadius.m),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: colors.onPrimarySoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Automatisch erkannt – bitte prüfen.',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onPrimarySoft,
                      ),
                    ),
                    for (final line in [...details, ?notice, ?detail])
                      Text(
                        line,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onPrimarySoft,
                        ),
                      ),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      ...actions,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ziehgriff zum Verschieben einer Zutat oder eines Schritts. Beim
/// Berühren schließt sich die Tastatur, damit ein mehrzeiliges Feld beim
/// Ziehen nicht im Fokus bleibt.
class _DragHandle extends StatelessWidget {
  const _DragHandle({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      child: ReorderableDragStartListener(
        index: index,
        child: Tooltip(
          message: 'Verschieben',
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              Icons.drag_handle_rounded,
              color: FoodLogColors.of(context).inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Schalter im Übernahme-Hinweis: Text links, Schalter rechts, die ganze
/// Zeile ist tippbar und für VoiceOver ein Element.
class _BannerSwitch extends StatelessWidget {
  const _BannerSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(FoodLogRadius.s),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.onPrimarySoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aktion im Übernahme-Hinweis (z. B. „Ins Deutsche übersetzen“): Symbol
/// und Text in einer Zeile, mindestens 44 pt hoch, für VoiceOver ein
/// Button.
class _BannerAction extends StatelessWidget {
  const _BannerAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FoodLogRadius.s),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Icon(icon, size: 22, color: colors.onPrimarySoft),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onPrimarySoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fotofläche 4:3 oben im Editor.
class _CoverPicker extends StatelessWidget {
  const _CoverPicker({required this.photo, required this.onTap});

  final String? photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final path = photo;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        label: path == null ? 'Foto hinzufügen' : 'Foto ändern',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(FoodLogRadius.m),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(FoodLogRadius.m),
              child: path == null
                  ? Container(
                      color: colors.primarySoft,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_rounded,
                            size: 40,
                            color: colors.onPrimarySoft,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Foto hinzufügen',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.onPrimarySoft,
                            ),
                          ),
                        ],
                      ),
                    )
                  : Image(
                      image: ResizeImage(FileImage(File(path)), width: 1200),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Container(color: colors.primarySoft),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Auswahl der Einheit für „Ergibt“ als Reihe von Chips.
///
/// Fünf Einheiten passen nicht in ein Segment-Control; die Chips brechen bei
/// schmalen Geräten und großer Schrift in die nächste Zeile um.
class YieldUnitPicker extends StatelessWidget {
  const YieldUnitPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final YieldUnit selected;
  final ValueChanged<YieldUnit> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final unit in YieldUnit.values)
            ChoiceChip(
              key: ValueKey('yield-unit-${unit.name}'),
              label: Text(unit.plural),
              selected: unit == selected,
              onSelected: (_) => onChanged(unit),
            ),
        ],
      ),
    );
  }
}
