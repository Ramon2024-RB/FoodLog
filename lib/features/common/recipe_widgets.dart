import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../domain/quantity.dart';
import '../../widgets/surface_group.dart';

/// Rezeptbild in Listen: 56 (Radius 14) bzw. 44 (Radius 10); ohne Bild eine
/// Fläche mit Buch-Symbol.
class RecipeThumb extends StatelessWidget {
  const RecipeThumb({super.key, required this.photo, this.size = 56});

  final File? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final radius = size >= 56 ? FoodLogRadius.thumb : FoodLogRadius.s;
    final placeholder = Container(
      width: size,
      height: size,
      color: colors.primarySoft,
      child: Icon(
        Icons.menu_book_rounded,
        size: size >= 56 ? 24 : 20,
        color: colors.onPrimarySoft,
      ),
    );

    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: photo == null
            ? placeholder
            : Image.file(
                photo!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
      ),
    );
  }
}

/// Metazeile eines Rezepts: „30 Min. · 4 Portionen“.
String recipeMeta(Recipe recipe) => [
  if (recipe.minutes > 0) '${recipe.minutes} Min.',
  recipe.yieldText,
].join(' · ');

/// Rezeptzeile: Bild 56, Titel (max. 2 Zeilen), Metazeile, Favorit.
class RecipeRow extends StatelessWidget {
  const RecipeRow({
    super.key,
    required this.recipe,
    required this.photo,
    required this.onTap,
    this.onLongPress,
    this.meta,
    this.metaColor,
    this.trailing,
    this.actions,
  });

  final Recipe recipe;
  final File? photo;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Abweichende Metazeile, z. B. „Alles da“ oder „Fehlt: Sahne“.
  final String? meta;
  final Color? metaColor;
  final Widget? trailing;

  /// Aktionen für VoiceOver (entsprechen dem langen Drücken).
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final metaText = meta ?? recipeMeta(recipe);

    return Semantics(
      customSemanticsActions: actions,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: MergeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              child: Row(
                children: [
                  RecipeThumb(photo: photo),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          recipe.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (recipe.favorite) ...[
                              Semantics(
                                label: 'Favorit',
                                child: Icon(
                                  Icons.favorite_rounded,
                                  size: 14,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                metaText,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: metaColor ?? colors.inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                  const ListChevron(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Teilt eine Zutatenzeile in Mengenangabe und Name, z. B. „250 g“ und
/// „Mehl“. Zeilen ohne Menge liefern eine leere Mengenangabe.
(String, String) splitIngredient(String line) {
  final parsed = Quantities.parseLine(line);
  final text = parsed.original;
  if (parsed.amount == null || !text.endsWith(parsed.name)) return ('', text);
  return (
    text.substring(0, text.length - parsed.name.length).trim(),
    parsed.name,
  );
}
