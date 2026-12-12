import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../data/models/shopping_item.dart';
import '../../data/shopping_storage.dart';
import '../../domain/departments.dart';
import '../../domain/ingredient_names.dart';
import '../../domain/quantity.dart';
import '../../domain/shopping_input.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../../widgets/swipe_row.dart';
import '../common/data_page.dart';
import 'shopping_item_sheets.dart';
import 'speech_input.dart';

/// Tab „Einkauf“: Eingabe oben, Artikel nach Abteilung, „Immer im Haus –
/// fehlt“ und einklappbarer Abschnitt „Erledigt“.
class ShoppingPage extends StatefulWidget {
  const ShoppingPage({super.key, required this.scrollController});

  final ScrollController scrollController;

  /// So lange bleibt ein abgehakter Artikel an seinem Platz.
  static const Duration completeDelay = Duration(seconds: 1);

  /// Erst nach so langer Stille ohne neuen Text endet die Spracheingabe von
  /// selbst; kürzere Sprechpausen beenden sie nicht.
  static const Duration speechSilence = Duration(seconds: 8);

  /// Spätestens nach dieser Zeit endet die Spracheingabe.
  static const Duration speechMaxDuration = Duration(minutes: 2);

  /// Höchstens so lange wird nach dem Beenden auf den letzten Text gewartet.
  static const Duration speechEndTimeout = Duration(seconds: 3);

  @override
  State<ShoppingPage> createState() => _ShoppingPageState();
}

enum _MenuAction { clearCompleted, deleteAll }

enum _ClearChoice { toPantry, remove }

class _ShoppingPageState extends State<ShoppingPage> with DataPage {
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  List<ShoppingItem> _items = [];
  List<PantryItem> _missingStaples = [];

  /// Gerade abgehakte Artikel, die noch kurz an ihrem Platz bleiben.
  final Map<String, Timer> _settling = {};
  bool _showCompleted = true;

  late final AppLifecycleListener _speechLifecycle;
  SpeechAvailability _speech = SpeechAvailability.unavailable;
  bool _speechChecked = false;
  _Listening _listening = _Listening.off;
  Timer? _speechTimer;
  Timer? _speechLimit;

  /// Erkannte Artikel vor dem Übernehmen; abgewählte werden nicht
  /// hinzugefügt.
  List<ShoppingEntry> _spoken = [];
  final Set<int> _unselected = {};

  SpeechInput get _speechInput => AppScope.of(context).speechInput;

  @override
  void initState() {
    super.initState();
    // Nach der Rückkehr aus den Einstellungen neu prüfen; beim Verlassen
    // der App endet eine laufende Aufnahme.
    _speechLifecycle = AppLifecycleListener(
      onResume: _checkSpeech,
      onInactive: _cancelListening,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_speechChecked) return;
    _speechChecked = true;
    _checkSpeech();
  }

  Future<void> _checkSpeech() async {
    final availability = await _speechInput.availability();
    if (mounted) setState(() => _speech = availability);
  }

  @override
  void readData() {
    _items = stores.shopping.getItems();
    final openKeys = {
      for (final item in _items)
        if (!item.completed) IngredientNames.key(item.name),
    };
    // Grundvorrat mit Menge 0, der nicht offen auf der Liste steht.
    _missingStaples = stores.pantry
        .getItems()
        .where((item) => item.staple && item.quantity <= 0)
        .where((item) => !openKeys.contains(IngredientNames.key(item.name)))
        .toList();
  }

  @override
  void dispose() {
    for (final timer in _settling.values) {
      timer.cancel();
    }
    _speechLifecycle.dispose();
    _speechTimer?.cancel();
    _speechLimit?.cancel();
    if (_listening != _Listening.off) unawaited(_speechInput.cancel());
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _run(void Function() action) {
    try {
      action();
      refresh();
    } on Object catch (error) {
      showFailure(context, saveFailedText, error: error);
    }
  }

  void _submit() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final parsed = ShoppingInput.parse(text);
    _run(
      () => stores.shopping.add(
        name: parsed.name,
        quantity: parsed.quantity,
        unit: parsed.unit,
      ),
    );
    _input.clear();
    _inputFocus.requestFocus();
    setState(() {});
  }

  Future<void> _onMicrophone() async {
    if (_listening == _Listening.recording) return _stopListening();
    if (_listening == _Listening.finishing) return;
    final speech = _speechInput;
    final SpeechPermission permission;
    try {
      permission = await speech.requestPermission();
    } on Object catch (error) {
      if (mounted) showFailure(context, _speechFailedText, error: error);
      return;
    }
    if (!mounted) return;
    switch (permission) {
      case SpeechPermission.granted:
        break;
      case SpeechPermission.unavailable:
        setState(() => _speech = SpeechAvailability.unavailable);
        showMessage(
          context,
          'Die Spracheingabe ist auf diesem iPhone nicht verfügbar.',
        );
        return;
      case SpeechPermission.denied:
        final open = await confirmDialog(
          context,
          title: 'Spracheingabe nicht erlaubt',
          message:
              'Erlaube FoodLog in den iPhone-Einstellungen den Zugriff auf '
              'Mikrofon und Spracherkennung. Deine Sprache wird nur auf '
              'diesem iPhone erkannt.',
          confirmLabel: 'Einstellungen öffnen',
        );
        if (open) await speech.openSystemSettings();
        return;
    }
    setState(() {
      _speech = SpeechAvailability.available;
      _spoken = [];
      _unselected.clear();
      _listening = _Listening.recording;
    });
    _input.clear();
    _inputFocus.unfocus();
    try {
      await speech.start(onText: _onSpeechText, onEnd: _onSpeechEnd);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _listening = _Listening.off);
      showFailure(context, _speechFailedText, error: error);
      return;
    }
    _restartSpeechTimer();
    _speechLimit?.cancel();
    _speechLimit = Timer(ShoppingPage.speechMaxDuration, _stopListening);
  }

  static const String _speechFailedText =
      'Die Spracheingabe konnte nicht gestartet werden. Bitte versuche es '
      'noch einmal.';

  void _restartSpeechTimer() {
    _speechTimer?.cancel();
    _speechTimer = Timer(ShoppingPage.speechSilence, _stopListening);
  }

  void _onSpeechText(String text) {
    if (!mounted || _listening == _Listening.off) return;
    if (text == _input.text) return;
    _input.text = text;
    // Nach dem Beenden kommt noch der endgültige Text, ohne neue Wartezeit.
    if (_listening == _Listening.finishing) return;
    _restartSpeechTimer();
  }

  Future<void> _stopListening() async {
    if (!mounted || _listening != _Listening.recording) return;
    setState(() => _listening = _Listening.finishing);
    _speechLimit?.cancel();
    // Bleibt die letzte Rückmeldung aus, wird mit dem bisherigen Text
    // weitergemacht.
    _speechTimer?.cancel();
    _speechTimer = Timer(ShoppingPage.speechEndTimeout, () {
      unawaited(_speechInput.cancel());
      _onSpeechEnd(false);
    });
    try {
      await _speechInput.stop();
    } on Object catch (error) {
      debugPrint('FoodLog: Spracheingabe nicht beendet – $error');
      _speechTimer?.cancel();
      _onSpeechEnd(true);
    }
  }

  void _onSpeechEnd(bool failed) {
    if (!mounted || _listening == _Listening.off) return;
    _speechTimer?.cancel();
    _speechLimit?.cancel();
    final entries = ShoppingInput.parseSpoken(_input.text);
    _input.clear();
    setState(() {
      _listening = _Listening.off;
      _spoken = entries;
      _unselected.clear();
    });
    if (failed) debugPrint('FoodLog: Spracherkennung abgebrochen');
    if (entries.isEmpty) {
      showMessage(context, 'Nichts verstanden. Bitte versuche es noch einmal.');
    }
  }

  void _cancelListening() {
    if (_listening == _Listening.off) return;
    _speechTimer?.cancel();
    _speechLimit?.cancel();
    unawaited(_speechInput.cancel());
    _input.clear();
    setState(() => _listening = _Listening.off);
  }

  void _toggleSpoken(int index) {
    setState(() {
      if (!_unselected.remove(index)) _unselected.add(index);
    });
  }

  void _addSpoken() {
    final selected = [
      for (var i = 0; i < _spoken.length; i++)
        if (!_unselected.contains(i)) _spoken[i],
    ];
    _run(() {
      for (final entry in selected) {
        stores.shopping.add(
          name: entry.name,
          quantity: entry.quantity,
          unit: entry.unit,
        );
      }
    });
    _discardSpoken();
  }

  void _discardSpoken() {
    setState(() {
      _spoken = [];
      _unselected.clear();
    });
  }

  void _toggle(ShoppingItem item) {
    HapticFeedback.selectionClick();
    final completed = !item.completed;
    _run(() => stores.shopping.setCompleted(item.id, completed));
    _settling.remove(item.id)?.cancel();
    if (completed) {
      _settling[item.id] = Timer(ShoppingPage.completeDelay, () {
        if (!mounted) return;
        setState(() => _settling.remove(item.id));
      });
    }
  }

  void _delete(ShoppingItem item) {
    _run(() => stores.shopping.delete(item.id));
    showUndoMessage(
      context,
      '„${item.name}“ gelöscht',
      onUndo: () => _run(() => stores.shopping.restore(item)),
    );
  }

  Future<void> _changeDepartment(ShoppingItem item) async {
    final department = await showOptionsSheet<Department>(
      context,
      title: 'Abteilung ändern',
      options: [
        for (final department in Department.values)
          SheetOption(
            value: department,
            label: department.label,
            selected: department == item.department,
          ),
      ],
    );
    if (department == null || !mounted) return;
    _run(() => stores.shopping.setDepartment(item, department));
  }

  Future<void> _itemActions(ShoppingItem item) async {
    final action = await showOptionsSheet<String>(
      context,
      title: item.name,
      options: const [
        SheetOption(
          value: 'edit',
          label: 'Bearbeiten',
          icon: Icons.edit_rounded,
        ),
        SheetOption(
          value: 'department',
          label: 'Abteilung ändern',
          icon: Icons.storefront_rounded,
        ),
        SheetOption(
          value: 'delete',
          label: 'Löschen',
          icon: Icons.delete_outline_rounded,
          destructive: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'edit':
        await showShoppingItemEditor(
          context,
          storage: stores.shopping,
          item: item,
        );
      case 'department':
        await _changeDepartment(item);
      case 'delete':
        _delete(item);
    }
  }

  void _addStaple(PantryItem item) {
    _run(() => stores.shopping.addRestockItems([item]));
  }

  Future<void> _onMenu(_MenuAction action) async {
    switch (action) {
      case _MenuAction.clearCompleted:
        await _clearCompleted();
      case _MenuAction.deleteAll:
        await _deleteAll();
    }
  }

  Future<void> _clearCompleted() async {
    final completed = _items.where((item) => item.completed).toList();
    if (completed.isEmpty) {
      showMessage(context, 'Keine erledigten Artikel.');
      return;
    }
    final choice = await showOptionsSheet<_ClearChoice>(
      context,
      title: 'Erledigte entfernen',
      options: const [
        SheetOption(
          value: _ClearChoice.toPantry,
          label: 'In den Vorrat übernehmen',
          icon: Icons.kitchen_rounded,
        ),
        SheetOption(
          value: _ClearChoice.remove,
          label: 'Nur entfernen',
          icon: Icons.remove_done_rounded,
        ),
      ],
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case _ClearChoice.remove:
        _run(stores.shopping.deleteCompleted);
        showUndoMessage(
          context,
          completed.length == 1
              ? '1 Artikel entfernt'
              : '${completed.length} Artikel entfernt',
          onUndo: () => _run(() {
            for (final item in completed) {
              stores.shopping.restore(item);
            }
          }),
        );
      case _ClearChoice.toPantry:
        await _transferToPantry(completed);
    }
  }

  /// Übernimmt alle abgehakten Artikel in den Vorrat – auch die, die nach
  /// dem Abhaken noch kurz an ihrem Platz stehen. Für frische Ware wird
  /// vorher das Datum abgefragt; „Rückgängig“ stellt Liste und Vorrat wieder
  /// her.
  Future<void> _transferToPantry(List<ShoppingItem> completed) async {
    final fresh = completed.where((item) => item.department.isFresh).toList();
    final Map<String, PurchaseDate>? dates = fresh.isEmpty
        ? const {}
        : await askPurchaseDates(context, fresh);
    if (dates == null || !mounted) return;
    final PantryTransfer transfer;
    try {
      transfer = stores.shopping.transferCompletedToPantry(dates: dates);
    } on Object catch (error) {
      showFailure(
        context,
        'Die Artikel konnten nicht in den Vorrat übernommen werden. '
        'Bitte versuche es noch einmal.',
        error: error,
      );
      return;
    }
    refresh();
    showUndoMessage(
      context,
      transfer.count == 1
          ? '1 Artikel in den Vorrat übernommen'
          : '${transfer.count} Artikel in den Vorrat übernommen',
      onUndo: () => _run(() => stores.shopping.undoTransfer(transfer)),
    );
  }

  Future<void> _deleteAll() async {
    final items = List.of(_items);
    if (items.isEmpty) return;
    final confirmed = await confirmDialog(
      context,
      title: 'Alle Artikel löschen?',
      confirmLabel: 'Alle löschen',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    _run(stores.shopping.deleteAll);
    showUndoMessage(
      context,
      'Einkaufsliste geleert',
      onUndo: () => _run(() {
        for (final item in items) {
          stores.shopping.restore(item);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return LargeTitleScaffold(
      title: 'Einkauf',
      controller: widget.scrollController,
      actions: [
        PopupMenuButton<_MenuAction>(
          tooltip: 'Weitere Aktionen',
          icon: const Icon(Icons.more_horiz_rounded),
          onSelected: _onMenu,
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: _MenuAction.clearCompleted,
              child: Text('Erledigte entfernen'),
            ),
            PopupMenuItem(
              value: _MenuAction.deleteAll,
              child: Text(
                'Alle Artikel löschen',
                style: TextStyle(color: colors.error),
              ),
            ),
          ],
        ),
      ],
      slivers: [
        if (loading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (loadFailed)
          SliverFillRemaining(
            child: LoadErrorState(
              text:
                  'Die Einkaufsliste konnte nicht geladen werden. Bitte '
                  'versuche es noch einmal.',
              error: loadError,
              onRetry: retry,
            ),
          )
        else
          SliverList.list(children: _content()),
      ],
    );
  }

  List<Widget> _content() {
    final open = _items
        .where((item) => !item.completed || _settling.containsKey(item.id))
        .toList();
    final done = _items
        .where((item) => item.completed && !_settling.containsKey(item.id))
        .toList();
    // Wie beim Übernehmen zählen auch Artikel, die gerade abgehakt wurden.
    final completedCount = _items.where((item) => item.completed).length;

    return [
      if (_spoken.isNotEmpty)
        _SpokenPreview(
          entries: _spoken,
          unselected: _unselected,
          onToggle: _toggleSpoken,
          onAdd: _unselected.length == _spoken.length ? null : _addSpoken,
          onDiscard: _discardSpoken,
        ),
      _InputCard(
        controller: _input,
        focusNode: _inputFocus,
        onSubmit: _submit,
        listening: _listening != _Listening.off,
        finishing: _listening == _Listening.finishing,
        onMicrophone: _speech == SpeechAvailability.unavailable
            ? null
            : _onMicrophone,
      ),
      if (_listening == _Listening.recording)
        _ListeningHint(onDone: _stopListening),
      if (open.isEmpty && _missingStaples.isEmpty && done.isEmpty)
        EmptyState(
          icon: Icons.shopping_cart_rounded,
          title: 'Alles erledigt',
          text: _speech == SpeechAvailability.unavailable
              ? 'Füge oben Artikel hinzu, z. B. „2 l Milch“.'
              : 'Füge Artikel hinzu – per Tastatur oder Sprache.',
        ),
      for (final department in Department.values)
        if (open.any((item) => item.department == department)) ...[
          GroupSectionTitle(title: department.label),
          SurfaceGroup(
            dividerIndent: 60,
            children: [
              for (final item in open.where(
                (item) => item.department == department,
              ))
                _row(item),
            ],
          ),
        ],
      if (_missingStaples.isNotEmpty) ...[
        const GroupSectionTitle(title: 'Immer im Haus – fehlt'),
        SurfaceGroup(
          dividerIndent: 16,
          children: [
            for (final item in _missingStaples)
              GroupRow(
                title: item.name,
                showChevron: false,
                minHeight: 52,
                semanticLabel: '${item.name}, Immer im Haus, fehlt',
                stackTrailing: true,
                trailing: FilledButton(
                  style: tonalButtonStyle(context),
                  onPressed: () => _addStaple(item),
                  child: Text(
                    'Hinzufügen',
                    semanticsLabel: '${item.name} hinzufügen',
                  ),
                ),
              ),
          ],
        ),
      ],
      if (completedCount > 0)
        _TransferButton(
          count: completedCount,
          onPressed: () => _transferToPantry(
            _items.where((item) => item.completed).toList(),
          ),
        ),
      if (done.isNotEmpty) ...[
        GroupSectionTitle(
          title: 'Erledigt (${done.length})',
          trailing: IconButton(
            tooltip: _showCompleted
                ? 'Erledigte einklappen'
                : 'Erledigte zeigen',
            onPressed: () => setState(() => _showCompleted = !_showCompleted),
            icon: Icon(
              _showCompleted
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
            ),
          ),
        ),
        if (_showCompleted)
          SurfaceGroup(
            dividerIndent: 60,
            children: [for (final item in done) _row(item)],
          ),
      ],
    ];
  }

  Widget _row(ShoppingItem item) {
    return SwipeRow(
      key: ValueKey('shopping-${item.id}'),
      onDelete: () => _delete(item),
      child: _ShoppingRow(
        item: item,
        onToggle: () => _toggle(item),
        onLongPress: () => _itemActions(item),
        actions: {
          const CustomSemanticsAction(label: 'Bearbeiten'): () =>
              showShoppingItemEditor(
                context,
                storage: stores.shopping,
                item: item,
              ),
          const CustomSemanticsAction(label: 'Abteilung ändern'): () =>
              _changeDepartment(item),
          const CustomSemanticsAction(label: 'Löschen'): () => _delete(item),
        },
      ),
    );
  }
}

/// Zustand der Spracheingabe.
enum _Listening {
  off,
  recording,

  /// Aufnahme beendet, der letzte Text wird noch erkannt.
  finishing,
}

/// Eingabe-Karte „Artikel hinzufügen“: Eingabetaste fügt hinzu und behält
/// den Fokus. Rechts das Mikrofon, solange das Feld leer ist – nur wenn die
/// Spracherkennung auf dem Gerät verfügbar ist ([onMicrophone] nicht `null`).
class _InputCard extends StatelessWidget {
  const _InputCard({
    required this.controller,
    required this.focusNode,
    required this.onSubmit,
    required this.listening,
    required this.finishing,
    required this.onMicrophone,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmit;
  final bool listening;

  /// Aufnahme beendet, der letzte Text wird noch erkannt.
  final bool finishing;
  final VoidCallback? onMicrophone;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
        boxShadow: colors.shadowCard,
      ),
      padding: const EdgeInsets.only(left: 20, right: 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              readOnly: listening,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSubmit(),
              onTapOutside: (_) => focusNode.unfocus(),
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: InputDecoration(
                hintText: finishing
                    ? 'Einen Moment …'
                    : listening
                    ? 'Ich höre zu …'
                    : 'Artikel hinzufügen',
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                isCollapsed: true,
              ),
            ),
          ),
          // Zählt zum Textfeld: „Hinzufügen“ lässt die Tastatur offen.
          TextFieldTapRegion(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                if (finishing) {
                  return Semantics(
                    label: 'Sprache wird erkannt',
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ),
                  );
                }
                if (listening) {
                  return IconButton(
                    tooltip: 'Spracheingabe beenden',
                    onPressed: onMicrophone,
                    style: IconButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    ),
                    icon: const Icon(Icons.mic_rounded),
                  );
                }
                if (controller.text.trim().isNotEmpty) {
                  return IconButton(
                    tooltip: 'Hinzufügen',
                    onPressed: onSubmit,
                    icon: Icon(Icons.add_circle_rounded, color: colors.primary),
                  );
                }
                if (onMicrophone != null) {
                  return IconButton(
                    tooltip: 'Spracheingabe',
                    onPressed: onMicrophone,
                    icon: Icon(Icons.mic_none_rounded, color: colors.primary),
                  );
                }
                return const SizedBox(width: 12);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Hinweis unter dem Eingabefeld, solange zugehört wird: Pausen beenden die
/// Aufnahme nicht, „Fertig“ beendet sie.
class _ListeningHint extends StatelessWidget {
  const _ListeningHint({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 4, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Sprich einfach weiter – tippe auf Fertig, wenn du alles hast.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.inkSecondary),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onDone, child: const Text('Fertig')),
        ],
      ),
    );
  }
}

/// Per Sprache erkannte Artikel über dem Eingabefeld: Tippen wählt einen
/// Artikel ab (oder wieder an), „Hinzufügen“ übernimmt die ausgewählten.
class _SpokenPreview extends StatelessWidget {
  const _SpokenPreview({
    required this.entries,
    required this.unselected,
    required this.onToggle,
    required this.onAdd,
    required this.onDiscard,
  });

  final List<ShoppingEntry> entries;
  final Set<int> unselected;
  final ValueChanged<int> onToggle;
  final VoidCallback? onAdd;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final count = entries.length - unselected.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < entries.length; i++)
                Builder(
                  builder: (context) {
                    final selected = !unselected.contains(i);
                    return FilterChip(
                      label: Text(_label(entries[i])),
                      selected: selected,
                      onSelected: (_) => onToggle(i),
                      selectedColor: colors.primarySoft,
                      backgroundColor: colors.surface,
                      showCheckmark: true,
                      checkmarkColor: colors.onPrimarySoft,
                      side: BorderSide(
                        color: selected ? Colors.transparent : colors.line,
                      ),
                      labelStyle: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? colors.onPrimarySoft
                            : colors.inkSecondary,
                        decoration: selected
                            ? null
                            : TextDecoration.lineThrough,
                        decorationColor: colors.inkSecondary,
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Tippe auf einen Artikel, um ihn abzuwählen.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.inkSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: onDiscard,
                  child: const Text('Verwerfen'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: onAdd,
                  child: Text(
                    'Hinzufügen ($count)',
                    semanticsLabel: count == 1
                        ? '1 Artikel hinzufügen'
                        : '$count Artikel hinzufügen',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _label(ShoppingEntry entry) {
    final quantity = Quantities.formatStored(entry.quantity, entry.unit);
    return quantity.isEmpty ? entry.name : '$quantity ${entry.name}';
  }
}

/// Button „In den Vorrat übernehmen“ über den erledigten Artikeln; die Zahl
/// nennt alle abgehakten Artikel.
class _TransferButton extends StatelessWidget {
  const _TransferButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // Bei großer Schrift bricht der Text um: ohne Icon und mit Karten-
    // Rundung statt Pillenform, damit der Button nicht zum Oval wird.
    final stacked = useStackedLayout(context);
    final style = tonalButtonStyle(context).copyWith(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      shape: stacked
          ? WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FoodLogRadius.m),
              ),
            )
          : null,
    );
    final label = Text(
      'In den Vorrat übernehmen ($count)',
      textAlign: TextAlign.center,
      semanticsLabel: count == 1
          ? '1 erledigten Artikel in den Vorrat übernehmen'
          : '$count erledigte Artikel in den Vorrat übernehmen',
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: stacked
          ? FilledButton(style: style, onPressed: onPressed, child: label)
          : FilledButton.icon(
              style: style,
              onPressed: onPressed,
              icon: const Icon(Icons.kitchen_rounded),
              label: label,
            ),
    );
  }
}

/// Einkaufszeile: ein Element für VoiceOver (Name, Menge, erledigt).
class _ShoppingRow extends StatelessWidget {
  const _ShoppingRow({
    required this.item,
    required this.onToggle,
    required this.onLongPress,
    required this.actions,
  });

  final ShoppingItem item;
  final VoidCallback onToggle;
  final VoidCallback onLongPress;
  final Map<CustomSemanticsAction, VoidCallback> actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final quantity = Quantities.formatStored(item.quantity, item.unit);
    final spoken = Quantities.spokenStored(item.quantity, item.unit);
    final done = item.completed;
    // Bei großer Schrift steht die Menge unter dem Namen.
    final stacked = useStackedLayout(context);
    final quantityText = Text(
      quantity,
      style: theme.textTheme.labelMedium?.copyWith(color: colors.inkSecondary),
    );
    final name = Text(
      item.name,
      style: theme.textTheme.bodyLarge?.copyWith(
        color: done ? colors.inkSecondary : colors.ink,
        decoration: done ? TextDecoration.lineThrough : null,
        decorationColor: colors.inkSecondary,
      ),
    );

    return Semantics(
      checked: done,
      label: spoken.isEmpty ? item.name : '${item.name}, $spoken',
      onTapHint: done ? 'Wieder offen' : 'Abhaken',
      customSemanticsActions: actions,
      excludeSemantics: true,
      child: InkWell(
        onTap: onToggle,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 24,
                    color: done ? colors.herb : colors.inkSecondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: stacked && quantity.isNotEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            name,
                            const SizedBox(height: 2),
                            quantityText,
                          ],
                        )
                      : name,
                ),
                if (!stacked && quantity.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  quantityText,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
