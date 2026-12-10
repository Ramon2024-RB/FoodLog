import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../data/models/recipe.dart';
import '../../data/recipe_storage.dart';
import '../../domain/quantity.dart';
import '../cooking/cooked_flow.dart';

/// Vorschau eines gespeicherten Fotos; fehlende Dateien zeigen ein Symbol.
Widget recipePhotoPreview(File file, {double height = 120}) {
  return ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: Image.file(
      file,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        height: height,
        color: Colors.black12,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined),
      ),
    ),
  );
}

/// Zeigt ein Rezept mit „Ergibt“-Umrechnung, gruppierten Zutaten und
/// „Gekocht“. [servings] startet die Umrechnung mit einer anderen Menge
/// (z. B. den geplanten Portionen). [onEdit] und [onDelete] blenden die
/// passenden Knöpfe ein. [onCooked] wird nach bestätigtem „Gekocht“
/// aufgerufen.
Future<void> showRecipeDetail(
  BuildContext context, {
  required Recipe recipe,
  required RecipeStorage storage,
  int? servings,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
  VoidCallback? onCooked,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _RecipeDetail(
      recipe: recipe,
      storage: storage,
      initialYield: servings ?? recipe.yieldCount,
      onEdit: onEdit,
      onDelete: onDelete,
      onCooked: onCooked,
    ),
  );
}

class _RecipeDetail extends StatefulWidget {
  const _RecipeDetail({
    required this.recipe,
    required this.storage,
    required this.initialYield,
    required this.onEdit,
    required this.onDelete,
    required this.onCooked,
  });

  final Recipe recipe;
  final RecipeStorage storage;
  final int initialYield;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onCooked;

  @override
  State<_RecipeDetail> createState() => _RecipeDetailState();
}

class _RecipeDetailState extends State<_RecipeDetail> {
  late int _yield = widget.initialYield;
  late final List<RecipePhoto> _photos = widget.storage.getPhotos(
    widget.recipe.id,
  );

  Future<void> _cooked() async {
    final confirmed = await showCookedFlow(
      context,
      recipe: widget.recipe,
      servings: _yield,
    );
    if (confirmed) widget.onCooked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final theme = Theme.of(context);
    final photos = _photos;
    final scaled = _yield != recipe.yieldCount;
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(recipe.title, style: theme.textTheme.headlineSmall),
              ),
              if (widget.onEdit != null)
                IconButton(
                  tooltip: 'Bearbeiten',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onEdit!();
                  },
                ),
              if (widget.onDelete != null)
                IconButton(
                  tooltip: 'Löschen',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onDelete!();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...photos
              .where((photo) => photo.isCover)
              .map(
                (photo) => recipePhotoPreview(
                  widget.storage.photoFile(photo),
                  height: 230,
                ),
              ),
          if (recipe.description.isNotEmpty) Text(recipe.description),
          const SizedBox(height: 12),
          Chip(
            avatar: const Icon(Icons.schedule, size: 18),
            label: Text('${recipe.minutes} Min.'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ergibt',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Verringern',
                onPressed: _yield > 1 ? () => setState(() => _yield--) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                recipe.yieldUnit.format(_yield),
                style: theme.textTheme.titleMedium,
              ),
              IconButton(
                tooltip: 'Erhöhen',
                onPressed: _yield < 999 ? () => setState(() => _yield++) : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          if (scaled)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mengen umgerechnet',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _yield = recipe.yieldCount),
                  child: const Text('Zurücksetzen'),
                ),
              ],
            ),
          const SizedBox(height: 12),
          if (recipe.ingredientLines.isEmpty)
            const Text('Keine Zutaten eingetragen'),
          for (final group in recipe.ingredientGroups) ...[
            const SizedBox(height: 8),
            Text(group.title ?? 'Zutaten', style: theme.textTheme.titleMedium),
            for (final line in group.lines)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.circle, size: 8),
                title: Text(
                  Quantities.scaleIngredient(line, recipe.yieldCount, _yield),
                ),
              ),
          ],
          if (photos.any((photo) => photo.stepIndex == null)) ...[
            const SizedBox(height: 16),
            Text('Weitere Bilder', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            ...photos
                .where((photo) => photo.stepIndex == null)
                .map(
                  (photo) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: recipePhotoPreview(
                      widget.storage.photoFile(photo),
                      height: 200,
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 20),
          Text('Zubereitung', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (recipe.steps.isEmpty)
            const Text('Keine Zubereitungsschritte eingetragen'),
          ...recipe.steps.asMap().entries.map(
            (entry) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: CircleAvatar(
                    radius: 15,
                    child: Text('${entry.key + 1}'),
                  ),
                  title: Text(entry.value),
                  contentPadding: EdgeInsets.zero,
                ),
                ...photos
                    .where((photo) => photo.stepIndex == entry.key)
                    .map(
                      (photo) => Padding(
                        padding: const EdgeInsets.only(left: 40, bottom: 10),
                        child: recipePhotoPreview(
                          widget.storage.photoFile(photo),
                          height: 170,
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _cooked,
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Gekocht'),
          ),
        ],
      ),
    );
  }
}
