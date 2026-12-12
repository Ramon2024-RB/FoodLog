import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/recipe.dart';
import '../../domain/ingredient_matcher.dart';
import '../../domain/quantity.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/nav_bar.dart';
import '../../widgets/surface_group.dart';
import '../common/data_page.dart';
import '../common/recipe_widgets.dart';
import '../cooking/cooked_flow.dart';
import '../meal_planner/plan_sheets.dart';
import '../shopping/missing_items.dart';
import 'recipe_actions.dart';
import 'recipe_editor_sheet.dart';
import 'recipe_search.dart';

/// Rezeptdetail: Kopfbild, „Ergibt“ mit Umrechnung, Zutaten mit
/// Vorratsstatus, Zubereitung, Notizen und fixierter „Kochmodus starten“.
class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({
    super.key,
    required this.recipeId,
    this.initialServings,
    this.planEntryId,
  });

  final String recipeId;

  /// Startmenge, z. B. die geplanten Portionen; sonst „Ergibt“.
  final int? initialServings;

  /// Plan-Eintrag, der nach „Gekocht“ abgehakt wird.
  final String? planEntryId;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

enum _MenuAction { favorite, plan, folder, cooked, delete }

class _RecipeDetailPageState extends State<RecipeDetailPage> with DataPage {
  Recipe? _recipe;
  List<RecipeFolder> _folders = [];
  List<RecipePhoto> _photos = [];
  List<PantryItem> _pantry = [];
  int? _servings;

  @override
  void readData() {
    _recipe = stores.recipes.getRecipe(widget.recipeId);
    _folders = stores.recipes.getFolders();
    _photos = stores.recipes.getPhotos(widget.recipeId);
    _pantry = stores.pantry.getItems();
  }

  int _baseYield(Recipe recipe) =>
      recipe.yieldCount > 0 ? recipe.yieldCount : 1;

  int _currentServings(Recipe recipe) =>
      _servings ?? widget.initialServings ?? _baseYield(recipe);

  File? _file(RecipePhoto? photo) =>
      photo == null ? null : stores.recipes.photoFile(photo);

  Future<void> _edit(Recipe recipe) async {
    final saved = await showRecipeEditor(
      context,
      stores: stores,
      recipe: recipe,
    );
    // Nach einer Änderung von „Ergibt“ gilt die neue Grundmenge.
    if (saved && mounted) setState(() => _servings = null);
  }

  Future<void> _onMenu(_MenuAction action, Recipe recipe) async {
    switch (action) {
      case _MenuAction.favorite:
        toggleFavorite(context, stores, recipe);
      case _MenuAction.plan:
        await addRecipeToPlan(context, stores, recipe);
      case _MenuAction.folder:
        await chooseRecipeFolders(context, stores, recipe);
      case _MenuAction.cooked:
        await markCooked(
          context,
          recipe: recipe,
          servings: _currentServings(recipe),
          planEntryId: widget.planEntryId,
        );
      case _MenuAction.delete:
        final deleted = await confirmAndDeleteRecipe(context, stores, recipe);
        if (deleted && mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    return Scaffold(
      appBar: ClampedAppBar(
        appBar: AppBar(
          actions: [
            if (recipe != null) ...[
              NavTextAction(
                label: 'Bearbeiten',
                onPressed: () => _edit(recipe),
              ),
              _moreMenu(recipe),
            ],
          ],
        ),
      ),
      body: _body(recipe),
    );
  }

  Widget _moreMenu(Recipe recipe) {
    final colors = FoodLogColors.of(context);
    PopupMenuItem<_MenuAction> item(
      _MenuAction value,
      IconData icon,
      String label, {
      Color? color,
    }) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, color: color ?? colors.ink),
          const SizedBox(width: 12),
          Flexible(
            child: Text(label, style: TextStyle(color: color)),
          ),
        ],
      ),
    );

    return PopupMenuButton<_MenuAction>(
      tooltip: 'Weitere Aktionen',
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (action) => _onMenu(action, recipe),
      itemBuilder: (_) => [
        item(
          _MenuAction.favorite,
          recipe.favorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          recipe.favorite ? 'Aus Favoriten entfernen' : 'Zu Favoriten',
        ),
        item(
          _MenuAction.plan,
          Icons.calendar_month_rounded,
          'Zum Plan hinzufügen',
        ),
        item(_MenuAction.folder, Icons.folder_rounded, 'Ordner …'),
        item(_MenuAction.cooked, Icons.check_circle_rounded, 'Gekocht'),
        const PopupMenuDivider(),
        item(
          _MenuAction.delete,
          Icons.delete_outline_rounded,
          'Rezept löschen',
          color: colors.error,
        ),
      ],
    );
  }

  Widget _body(Recipe? recipe) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (loadFailed) {
      return LoadErrorState(
        text:
            'Das Rezept konnte nicht geladen werden. Bitte versuche es '
            'noch einmal.',
        error: loadError,
        onRetry: retry,
      );
    }
    if (recipe == null) {
      return const EmptyState(
        icon: Icons.menu_book_rounded,
        title: 'Rezept nicht gefunden',
        text: 'Das Rezept wurde gelöscht.',
      );
    }
    final colors = FoodLogColors.of(context);
    final servings = _currentServings(recipe);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        ListView(
          // Platz für den schwebenden Button: Schrifthöhe des Labels plus
          // Innenabstand und Abstand zum unteren Rand.
          padding: EdgeInsets.only(
            bottom:
                bottomInset +
                MediaQuery.textScalerOf(context).scale(17) * 1.2 +
                32 +
                40,
          ),
          children: _content(recipe, servings),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, 0.3],
                colors: [
                  colors.background.withValues(alpha: 0),
                  colors.background,
                ],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, bottomInset + 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                onPressed: () => startCookingMode(
                  context,
                  recipe,
                  servings: servings,
                  planEntryId: widget.planEntryId,
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Kochmodus starten'),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _content(Recipe recipe, int servings) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    final cover = _photos.where((photo) => photo.isCover).firstOrNull;
    final folder = RecipeSearch.folderNames(recipe, _folders);
    final match = IngredientMatcher.match(recipe, _pantry, servings);
    final base = _baseYield(recipe);

    return [
      if (cover != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(FoodLogRadius.m),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Semantics(
                image: true,
                label: 'Foto von ${recipe.title}',
                child: Image.file(
                  _file(cover)!,
                  fit: BoxFit.cover,
                  cacheWidth: 1200,
                  errorBuilder: (context, error, stackTrace) =>
                      ColoredBox(color: colors.primarySoft),
                ),
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Semantics(
          header: true,
          child: Text(recipe.title, style: theme.textTheme.headlineMedium),
        ),
      ),
      if (recipe.minutes > 0 || folder != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              if (recipe.minutes > 0) ...[
                Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: colors.inkSecondary,
                ),
                Text(
                  '${recipe.minutes} Min.',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
              ],
              if (recipe.minutes > 0 && folder != null)
                Text(
                  '·',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
              if (folder != null)
                Text(
                  folder,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 16),
      SurfaceGroup(
        children: [
          ServingsStepper(
            label: 'Ergibt',
            value: servings,
            unit: recipe.yieldUnit,
            onChanged: (value) => setState(() => _servings = value),
          ),
        ],
      ),
      if (servings != base)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 4, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Mengen umgerechnet',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _servings = base),
                child: const Text('Zurücksetzen'),
              ),
            ],
          ),
        ),
      ..._ingredients(recipe, servings, match),
      ..._steps(recipe),
      if (recipe.description.trim().isNotEmpty) ...[
        const GroupSectionTitle(title: 'Notizen'),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(16),
          decoration: FoodLogColors.of(context).card(),
          child: Text(
            recipe.description.trim(),
            style: theme.textTheme.bodyLarge,
          ),
        ),
      ],
    ];
  }

  List<Widget> _ingredients(Recipe recipe, int servings, RecipeMatch match) {
    final groups = recipe.ingredientGroups;
    if (groups.isEmpty) {
      return const [
        GroupSectionTitle(title: 'Zutaten'),
        GroupFooter('Keine Zutaten hinterlegt.'),
      ];
    }
    final base = _baseYield(recipe);
    // Breite der längsten Menge, damit alle Namen bündig in einer Spalte
    // stehen und keine Menge umbricht.
    final amountStyle = Theme.of(context).textTheme.titleMedium;
    final scaler = MediaQuery.textScalerOf(context);
    var amountWidth = 0.0;
    for (final group in groups) {
      for (final line in group.lines) {
        final (amount, _) = splitIngredient(
          Quantities.scaleIngredient(line, base, servings),
        );
        if (amount.isEmpty) continue;
        final painter = TextPainter(
          text: TextSpan(text: amount, style: amountStyle),
          textScaler: scaler,
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        if (painter.width > amountWidth) amountWidth = painter.width;
        painter.dispose();
      }
    }
    var index = 0;
    // Link-Zeilen am Ende der letzten Zutatengruppe: „Fehlendes“ nur, wenn
    // etwas fehlt; „Alle Zutaten“ immer.
    final links = [
      if (match.missing > 0)
        GroupLinkRow(
          label: 'Fehlendes auf die Einkaufsliste',
          onTap: () => addMissingToShopping(context, stores, match),
        ),
      GroupLinkRow(
        label: 'Alle Zutaten auf die Einkaufsliste',
        onTap: () =>
            addAllIngredientsToShopping(context, stores, recipe, servings),
      ),
    ];
    return [
      for (final (groupIndex, group) in groups.indexed) ...[
        GroupSectionTitle(title: group.title ?? 'Zutaten'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            for (final line in group.lines)
              _IngredientRow(
                text: Quantities.scaleIngredient(line, base, servings),
                amountWidth: amountWidth,
                state: index < match.ingredients.length
                    ? match.ingredients[index++].state
                    : null,
              ),
            // Die Link-Zeilen schließen die letzte Zutatengruppe ab.
            if (groupIndex == groups.length - 1) ...links,
          ],
        ),
      ],
    ];
  }

  List<Widget> _steps(Recipe recipe) {
    final rows = <Widget>[];
    for (var i = 0; i < recipe.steps.length; i++) {
      final text = recipe.steps[i].trim();
      if (text.isEmpty) continue;
      rows.add(
        _StepRow(
          number: rows.length + 1,
          text: text,
          photos: [
            for (final photo in _photos)
              if (photo.stepIndex == i) _file(photo)!,
          ],
        ),
      );
    }
    if (rows.isEmpty) return const [];
    return [
      const GroupSectionTitle(title: 'Zubereitung'),
      SurfaceGroup(dividerIndent: 56, children: rows),
    ];
  }
}

/// Zutatenzeile: Menge in fester Spalte, Name und Vorratsstatus.
class _IngredientRow extends StatelessWidget {
  const _IngredientRow({
    required this.text,
    required this.state,
    required this.amountWidth,
  });

  final String text;
  final IngredientState? state;

  /// Breite der längsten Menge im Rezept; die Mengenspalte ist mindestens
  /// 30 % und höchstens 50 % breit.
  final double amountWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    final (amount, name) = splitIngredient(text);
    final status = switch (state) {
      IngredientState.available => (
        Icons.check_circle_rounded,
        colors.herb,
        'vorrätig',
      ),
      IngredientState.insufficient => (
        Icons.error_outline_rounded,
        colors.warning,
        'zu wenig',
      ),
      IngredientState.missing => (
        Icons.radio_button_unchecked_rounded,
        colors.inkSecondary,
        'fehlt',
      ),
      IngredientState.verify => (
        Icons.help_outline_rounded,
        colors.inkSecondary,
        'bitte prüfen',
      ),
      IngredientState.assumed || null => null,
    };
    final stacked = useStackedLayout(context);
    final amountText = Text(amount, style: theme.textTheme.titleMedium);
    final nameText = Text(name, style: theme.textTheme.bodyLarge);

    return MergeSemantics(
      child: Semantics(
        label: [text, ?status?.$3].join(', '),
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (amount.isNotEmpty) amountText,
                            nameText,
                          ],
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) => Row(
                            // Menge und Name stehen auf einer Grundlinie.
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              SizedBox(
                                width: (amountWidth + 1).clamp(
                                  constraints.maxWidth * 0.3,
                                  constraints.maxWidth * 0.5,
                                ),
                                // Die Menge bricht nie um; nur extrem lange
                                // Mengen werden gekürzt.
                                child: Text(
                                  amount,
                                  style: theme.textTheme.titleMedium,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: nameText),
                            ],
                          ),
                        ),
                ),
                // Der Platz für den Status bleibt auch ohne Symbol frei,
                // damit die Namensspalte in jeder Zeile gleich beginnt.
                const SizedBox(width: 8),
                SizedBox(
                  width: 22,
                  child: status == null
                      ? null
                      : Tooltip(
                          message: status.$3,
                          child: Icon(status.$1, size: 22, color: status.$2),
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

/// Zubereitungsschritt: Nummer im Kreis, Text und Schrittfotos.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.text,
    required this.photos,
  });

  final int number;
  final String text;
  final List<File> photos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(
                  '$number',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onPrimarySoft,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: 'Schritt $number',
                  child: Text(text, style: theme.textTheme.bodyLarge),
                ),
                for (final photo in photos)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(FoodLogRadius.thumb),
                      child: Image.file(
                        photo,
                        fit: BoxFit.cover,
                        cacheWidth: 900,
                        semanticLabel: 'Foto zu Schritt $number',
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
