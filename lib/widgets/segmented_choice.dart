import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Eine Option in [SegmentedChoice].
class SegmentedChoiceOption<T> {
  const SegmentedChoiceOption({required this.value, required this.label});

  final T value;

  /// Kurze Beschriftung; sie wird nie getrennt oder umbrochen.
  final String label;
}

/// Auswahl aus wenigen Optionen (z. B. „MHD | Verbrauch bis | Keins“).
///
/// Passen alle Beschriftungen einzeilig nebeneinander, erscheint ein
/// Segment-Control; jedes Segment ist so breit wie seine Beschriftung, der
/// übrige Platz wird gleichmäßig verteilt. Reicht der Platz nicht (große
/// Schrift, schmales Gerät), stehen die Optionen untereinander mit Haken –
/// Wörter werden nie getrennt.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<SegmentedChoiceOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  /// Innenabstand links und rechts je Segment.
  static const double segmentPadding = 12;

  /// Höhe eines Segments bzw. einer Zeile der Liste.
  static const double minHeight = 44;

  static TextStyle? labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium
          ?.copyWith(fontWeight: FontWeight.w700);

  /// Natürliche Breiten der Segmente (Text plus Innenabstand).
  static List<double> naturalWidths(BuildContext context, List<String> labels) {
    final style = labelStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return [
      for (final label in labels)
        (TextPainter(
              text: TextSpan(text: label, style: style),
              textDirection: direction,
              textScaler: scaler,
              maxLines: 1,
            )..layout()).width.ceilToDouble() +
            2 * segmentPadding,
    ];
  }

  void _select(T value) {
    if (value == selected) return;
    HapticFeedback.selectionClick();
    onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = naturalWidths(context, [
          for (final option in options) option.label,
        ]);
        // Rand außen (2 × 1) und Trennlinien zwischen den Segmenten.
        final available = constraints.maxWidth - 2 - (options.length - 1);
        final needed = widths.fold<double>(0, (sum, width) => sum + width);
        if (needed <= available) {
          final extra = (available - needed) / options.length;
          return _Segments<T>(
            options: options,
            widths: [for (final width in widths) width + extra],
            selected: selected,
            onSelect: _select,
          );
        }
        return _VerticalChoice<T>(
          options: options,
          selected: selected,
          onSelect: _select,
        );
      },
    );
  }
}

class _Segments<T> extends StatelessWidget {
  const _Segments({
    required this.options,
    required this.widths,
    required this.selected,
    required this.onSelect,
  });

  final List<SegmentedChoiceOption<T>> options;
  final List<double> widths;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final style = SegmentedChoice.labelStyle(context);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, option) in options.indexed) ...[
                if (index > 0) VerticalDivider(width: 1, color: colors.line),
                Expanded(
                  // Breite anteilig zur natürlichen Breite; die Zeile füllt
                  // den Platz damit ohne Rundungsüberlauf.
                  flex: (widths[index] * 10).round(),
                  child: Semantics(
                    button: true,
                    selected: option.value == selected,
                    inMutuallyExclusiveGroup: true,
                    child: Material(
                      color: option.value == selected
                          ? colors.primarySoft
                          : Colors.transparent,
                      child: InkWell(
                        key: ValueKey('segment-${option.label}'),
                        onTap: () => onSelect(option.value),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: SegmentedChoice.minHeight,
                          ),
                          child: Center(
                            child: Text(
                              option.label,
                              maxLines: 1,
                              softWrap: false,
                              textAlign: TextAlign.center,
                              style: style?.copyWith(
                                color: option.value == selected
                                    ? colors.onPrimarySoft
                                    : colors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Umbruchfeste Darstellung: Optionen untereinander, die gewählte mit Haken.
class _VerticalChoice<T> extends StatelessWidget {
  const _VerticalChoice({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<SegmentedChoiceOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final style = SegmentedChoice.labelStyle(context);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.line),
        borderRadius: BorderRadius.circular(FoodLogRadius.tile),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FoodLogRadius.tile),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, option) in options.indexed) ...[
              if (index > 0) Divider(height: 1, color: colors.line),
              Semantics(
                button: true,
                selected: option.value == selected,
                inMutuallyExclusiveGroup: true,
                child: Material(
                  color: option.value == selected
                      ? colors.primarySoft
                      : Colors.transparent,
                  child: InkWell(
                    key: ValueKey('segment-${option.label}'),
                    onTap: () => onSelect(option.value),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: SegmentedChoice.minHeight,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                option.label,
                                style: style?.copyWith(
                                  color: option.value == selected
                                      ? colors.onPrimarySoft
                                      : colors.ink,
                                ),
                              ),
                            ),
                            if (option.value == selected)
                              ExcludeSemantics(
                                child: Icon(
                                  Icons.check_rounded,
                                  color: colors.onPrimarySoft,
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
          ],
        ),
      ),
    );
  }
}
