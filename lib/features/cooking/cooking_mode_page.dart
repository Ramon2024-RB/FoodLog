import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/recipe.dart';
import '../../domain/cooking_steps.dart';
import '../../domain/quantity.dart';
import '../../widgets/buttons.dart';
import '../../widgets/surface_group.dart';
import '../common/stores.dart';
import '../recipes/recipe_editor_sheet.dart';
import '../shopping/shopping_preview_sheet.dart';
import 'cooked_flow.dart';
import 'cooking_timers.dart';

/// Kochmodus im Vollbild: ein Schritt pro Seite, große Schrift, Timer aus
/// den Zeitangaben und am Ende „Fertig gekocht“ mit Vorratsabzug. Der
/// Bildschirm bleibt währenddessen an.
class CookingModePage extends StatefulWidget {
  const CookingModePage({
    super.key,
    required this.recipe,
    required this.servings,
    this.planEntryId,
  });

  final Recipe recipe;
  final int servings;
  final String? planEntryId;

  @override
  State<CookingModePage> createState() => _CookingModePageState();
}

enum _ExitChoice { keepCooking, cooked, quit }

class _CookingModePageState extends State<CookingModePage> {
  final PageController _pages = PageController();
  late final CookingTimers _timers;
  late final AppLifecycleListener _lifecycle;
  late Recipe _recipe = widget.recipe;
  final Set<int> _checkedIngredients = {};
  int _page = 0;

  List<String> get _steps => [
    for (final step in _recipe.steps)
      if (step.trim().isNotEmpty) step.trim(),
  ];

  @override
  void initState() {
    super.initState();
    _timers = CookingTimers(
      alerts: AppScope.of(context).timerAlerts,
      recipeTitle: widget.recipe.title,
    )..onFinished = _onTimerFinished;
    _lifecycle = AppLifecycleListener(onResume: _timers.tick);
    _setWakelock(true);
  }

  @override
  void dispose() {
    _setWakelock(false);
    _lifecycle.dispose();
    _timers.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _setWakelock(bool enable) async {
    try {
      await WakelockPlus.toggle(enable: enable);
    } on Object catch (error) {
      debugPrint('FoodLog: Bildschirmsperre nicht geändert – $error');
    }
  }

  void _onTimerFinished(CookingTimer timer) {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      'Timer Schritt ${timer.step} abgelaufen',
      Directionality.of(context),
      assertiveness: Assertiveness.assertive,
    );
  }

  String _scaled(String line) => Quantities.scaleIngredient(
    line,
    _recipe.yieldCount > 0 ? _recipe.yieldCount : 1,
    widget.servings,
  );

  void _goTo(int page) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _requestExit() async {
    // Mit laufendem Timer wird immer gefragt, auch auf dem ersten Schritt.
    final timerActive = _timers.hasActiveTimers;
    if (!timerActive && (_page == 0 || _steps.isEmpty)) {
      Navigator.of(context).pop();
      return;
    }
    final choice = await showDialog<_ExitChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kochmodus beenden?'),
        content: Text(
          timerActive
              ? 'Ein Timer läuft noch. Du kannst das Rezept jederzeit wieder '
                    'öffnen.'
              : 'Du kannst das Rezept jederzeit wieder öffnen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, _ExitChoice.quit),
            child: const Text('Beenden'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, _ExitChoice.cooked),
            child: const Text('Gekocht'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _ExitChoice.keepCooking),
            child: const Text('Weiter kochen'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case _ExitChoice.quit:
        Navigator.of(context).pop();
      case _ExitChoice.cooked:
        await _finishCooking();
      case _ExitChoice.keepCooking || null:
        break;
    }
  }

  Future<void> _finishCooking() async {
    final cooked = await markCooked(
      context,
      recipe: _recipe,
      servings: widget.servings,
      planEntryId: widget.planEntryId,
    );
    if (cooked && mounted) Navigator.of(context).pop();
  }

  Future<void> _editRecipe() async {
    final stores = Stores();
    try {
      await stores.open();
    } on Object catch (error) {
      debugPrint('FoodLog: Rezept nicht geöffnet – $error');
      return;
    }
    if (!mounted) return;
    final saved = await showRecipeEditor(
      context,
      stores: stores,
      recipe: _recipe,
    );
    if (!saved || !mounted) return;
    final updated = stores.recipes.getRecipe(_recipe.id);
    if (updated != null) setState(() => _recipe = updated);
  }

  Future<void> _startTimer(int step, DetectedTimer detected) async {
    HapticFeedback.selectionClick();
    await _timers.start(step, detected.duration);
    if (_timers.alertsAllowed || !mounted) return;
    // Der Hinweis erscheint nur einmal je App-Start.
    final controller = AppScope.of(context);
    if (controller.timerAlertsHintShown) return;
    controller.timerAlertsHintShown = true;
    final alerts = controller.timerAlerts;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Mitteilungen sind aus – bei gesperrtem Bildschirm kommt kein '
            'Alarm.',
          ),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Einstellungen',
            onPressed: alerts.openSystemSettings,
          ),
        ),
      );
  }

  Future<void> _timerActions(CookingTimer timer) async {
    if (timer.finished) {
      await _timers.cancel(timer);
      return;
    }
    final cancel = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: FilledButton(
            style: destructiveButtonStyle(sheetContext).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
            ),
            onPressed: () => Navigator.pop(sheetContext, true),
            child: const Text('Timer abbrechen'),
          ),
        ),
      ),
    );
    if (cancel == true) await _timers.cancel(timer);
  }

  void _showIngredients() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.55,
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);
            var index = 0;
            return ListView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 16,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Zutaten',
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
                  child: Text(
                    _recipe.yieldUnit.format(widget.servings),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: FoodLogColors.of(context).inkSecondary,
                    ),
                  ),
                ),
                if (_recipe.ingredientGroups.isEmpty)
                  const GroupFooter('Keine Zutaten hinterlegt.'),
                for (final group in _recipe.ingredientGroups) ...[
                  GroupSectionTitle(title: group.title ?? 'Für dieses Rezept'),
                  SurfaceGroup(
                    children: [
                      for (final line in group.lines)
                        Builder(
                          builder: (context) {
                            final position = index++;
                            return CheckRow(
                              title: _scaled(line),
                              checked: _checkedIngredients.contains(position),
                              onChanged: (value) {
                                setSheetState(() {
                                  if (value) {
                                    _checkedIngredients.add(position);
                                  } else {
                                    _checkedIngredients.remove(position);
                                  }
                                });
                              },
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final steps = _steps;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _timers,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(steps.length),
                if (steps.isNotEmpty) _progress(steps.length),
                if (_timers.timers.isNotEmpty) _timerPills(),
                Expanded(
                  child: steps.isEmpty
                      ? _noSteps()
                      : PageView.builder(
                          controller: _pages,
                          itemCount: steps.length,
                          onPageChanged: (page) {
                            setState(() => _page = page);
                            // VoiceOver liest beim Blättern den neuen Schritt.
                            SemanticsService.sendAnnouncement(
                              View.of(context),
                              'Schritt ${page + 1} von ${steps.length}. '
                              '${steps[page]}',
                              Directionality.of(context),
                            );
                          },
                          itemBuilder: (context, index) =>
                              _stepPage(index, steps[index]),
                        ),
                ),
                if (steps.isNotEmpty) _navigation(steps.length),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(int count) {
    final theme = Theme.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Row(
          children: [
            TextButton(onPressed: _requestExit, child: const Text('Fertig')),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  count == 0
                      ? _recipe.title
                      : 'Schritt ${_page + 1} von $count',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Zutaten',
              onPressed: _showIngredients,
              icon: const Icon(Icons.format_list_bulleted_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progress(int count) {
    final colors = FoodLogColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FoodLogRadius.pill),
          child: LinearProgressIndicator(
            value: (_page + 1) / count,
            minHeight: 4,
            color: colors.primary,
            backgroundColor: colors.line,
          ),
        ),
      ),
    );
  }

  Widget _timerPills() {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final timer in _timers.timers)
            Semantics(
              button: true,
              label: timer.finished
                  ? 'Timer Schritt ${timer.step}, Zeit um'
                  : 'Timer Schritt ${timer.step}, '
                        '${CookingSteps.spokenDuration(_timers.remaining(timer))}'
                        '${timer.running ? '' : ', pausiert'}',
              hint: timer.finished ? 'Entfernen' : null,
              onTapHint: timer.finished
                  ? 'Entfernen'
                  : timer.running
                  ? 'Pause'
                  : 'Weiter',
              onLongPressHint: timer.finished ? null : 'Timer abbrechen',
              excludeSemantics: true,
              child: Material(
                color: timer.finished ? colors.error : colors.primarySoft,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => timer.finished
                      ? _timers.cancel(timer)
                      : _timers.toggle(timer),
                  onLongPress: () => _timerActions(timer),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            timer.finished
                                ? Icons.alarm_rounded
                                : timer.running
                                ? Icons.timer_rounded
                                : Icons.pause_rounded,
                            size: 18,
                            color: timer.finished
                                ? colors.onError
                                : colors.onPrimarySoft,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _timers.label(timer),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: timer.finished
                                  ? colors.onError
                                  : colors.onPrimarySoft,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stepPage(int index, String text) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    final base = theme.textTheme.headlineMedium?.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: colors.ink,
    );
    final spans = <TextSpan>[];
    var position = 0;
    for (final range in CookingSteps.emphasis(text)) {
      if (range.start > position) {
        spans.add(TextSpan(text: text.substring(position, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
      position = range.end;
    }
    if (position < text.length) {
      spans.add(TextSpan(text: text.substring(position)));
    }
    final timers = CookingSteps.timers(text);
    final mentioned = CookingSteps.mentionedIngredients(
      text,
      _recipe.ingredientLines,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(TextSpan(style: base, children: spans)),
          if (timers.isNotEmpty) ...[
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final timer in timers)
                  FilledButton.icon(
                    style: tonalButtonStyle(context),
                    onPressed: () => _startTimer(index + 1, timer),
                    icon: const Icon(Icons.timer_rounded),
                    label: Text(
                      'Timer ${timer.label}',
                      semanticsLabel:
                          'Timer ${CookingSteps.spokenDuration(timer.duration)} '
                          'starten',
                    ),
                  ),
              ],
            ),
          ],
          if (mentioned.isNotEmpty) ...[
            const SizedBox(height: 20),
            for (final line in mentioned)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  _scaled(line),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: colors.inkSecondary,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _navigation(int count) {
    final last = _page == count - 1;
    final back = FilledButton(
      style: tonalButtonStyle(context)
          .copyWith(minimumSize: const WidgetStatePropertyAll(Size(0, 56))),
      onPressed: _page == 0 ? null : () => _goTo(_page - 1),
      child: const Text('Zurück'),
    );
    final next = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
      onPressed: last ? _finishCooking : () => _goTo(_page + 1),
      child: Text(last ? 'Fertig gekocht' : 'Weiter'),
    );
    final stacked = useStackedLayout(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [next, const SizedBox(height: 12), back],
            )
          : Row(
              children: [
                Expanded(child: back),
                const SizedBox(width: 12),
                Expanded(child: next),
              ],
            ),
    );
  }

  Widget _noSteps() {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Für dieses Rezept sind keine Schritte hinterlegt.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _editRecipe,
              child: const Text('Rezept bearbeiten'),
            ),
          ],
        ),
      ),
    );
  }
}
