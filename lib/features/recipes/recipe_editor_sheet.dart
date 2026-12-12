import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/editor_sheet.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_group.dart';
import '../common/stores.dart';
import 'folder_selection_sheet.dart';
import 'recipe_search.dart';

/// Öffnet den Rezepteditor („Neues Rezept“ bzw. „Rezept bearbeiten“).
/// Liefert `true`, wenn gespeichert wurde.
Future<bool> showRecipeEditor(
  BuildContext context, {
  required Stores stores,
  Recipe? recipe,
  String? folderId,
  bool favorite = false,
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

class _IngredientDraft {
  _IngredientDraft(String text, {required this.isHeading})
    : controller = TextEditingController(text: text);

  final String id = _newId();
  final TextEditingController controller;
  final FocusNode focusNode = FocusNode();
  final bool isHeading;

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
  _StepDraft(String text, {this.photo})
    : controller = TextEditingController(text: text);

  final String id = _newId();
  final TextEditingController controller;
  RecipePhoto? photo;
}

class _RecipeEditor extends StatefulWidget {
  const _RecipeEditor({
    required this.stores,
    required this.existing,
    required this.folderId,
    required this.favorite,
    required this.addedPaths,
    required this.usedPaths,
  });

  final Stores stores;
  final Recipe? existing;
  final String? folderId;
  final bool favorite;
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

  @override
  void initState() {
    super.initState();
    final recipe = widget.existing;
    _title = TextEditingController(text: recipe?.title ?? '');
    _minutes = TextEditingController(
      text: recipe == null || recipe.minutes <= 0 ? '' : '${recipe.minutes}',
    );
    _yieldCount = TextEditingController(text: '${recipe?.yieldCount ?? 2}');
    _notes = TextEditingController(text: recipe?.description ?? '');
    _yieldUnit = recipe?.yieldUnit ?? YieldUnit.portions;
    _folderIds = [
      ...?recipe?.folderIds,
      if (recipe == null && widget.folderId != null) widget.folderId!,
    ];
    _ingredients = [
      for (final entry in recipe?.ingredients ?? const <IngredientEntry>[])
        _IngredientDraft(entry.text, isHeading: entry.isHeading),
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
      for (final (index, text) in (recipe?.steps ?? const <String>[]).indexed)
        _StepDraft(
          text,
          photo: photos.where((photo) => photo.stepIndex == index).firstOrNull,
        ),
    ];
    if (_steps.isEmpty) _steps.add(_StepDraft(''));
    _initialState = _snapshot();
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

  /// Fragt nach der Quelle; liefert [ImageSource] oder [_removePhoto].
  Future<Object?> _askPhotoSource({required bool existing}) {
    return showOptionsSheet<Object>(
      context,
      title: 'Foto',
      options: [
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

  Future<RecipePhoto?> _importPhoto(ImageSource source, int stepIndex) async {
    try {
      // Fotos werden ohne Metadaten (z. B. Aufnahmeort) übernommen und als
      // Kopie im App-Ordner gespeichert.
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1800,
        requestFullMetadata: false,
      );
      if (picked == null) return null;
      final photoId = _newId();
      final path = await widget.stores.recipes.importPhoto(
        picked.path,
        photoId,
      );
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
    final source = await _askPhotoSource(existing: _cover != null);
    if (source == null || !mounted) return;
    if (source == _removePhoto) {
      setState(() => _cover = null);
      return;
    }
    final photo = await _importPhoto(
      source as ImageSource,
      RecipePhoto.coverStepIndex,
    );
    if (photo != null && mounted) setState(() => _cover = photo);
  }

  Future<void> _editStepPhoto(_StepDraft step) async {
    final source = await _askPhotoSource(existing: step.photo != null);
    if (source == null || !mounted) return;
    if (source == _removePhoto) {
      setState(() => step.photo = null);
      return;
    }
    final photo = await _importPhoto(source as ImageSource, 0);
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
              // Nur beim neuen Rezept sofort tippen; beim Bearbeiten bleibt
              // die Tastatur zu, bis ein Feld angetippt wird.
              autofocus: widget.existing == null,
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
              onReorderItem: (from, to) => setState(() {
                final item = _ingredients.removeAt(from);
                _ingredients.insert(to, item);
              }),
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
                                },
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: Tooltip(
                                    message: 'Verschieben',
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Icon(
                                        Icons.drag_handle_rounded,
                                        color: colors.inkSecondary,
                                      ),
                                    ),
                                  ),
                                ),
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
                    const CustomSemanticsAction(label: 'Schritt löschen'): () =>
                        _removeStep(step),
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GroupTextField(
                        controller: step.controller,
                        label: 'Schritt ${index + 1}',
                        maxLines: null,
                        minLines: 2,
                        onChanged: (_) => _changed(),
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
                                    widget.stores.recipes.photoFile(photo),
                                    width: 44,
                                    height: 44,
                                    fit: BoxFit.cover,
                                    cacheWidth: 132,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox(width: 44, height: 44),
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
