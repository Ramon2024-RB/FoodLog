import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/foodlog_colors.dart';
import '../../data/models/pantry_item.dart';
import '../../domain/expiry_labels.dart';
import '../../domain/quantity.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/surface_group.dart';

/// „500 g · Kühlschrank“ bzw. „aufgebraucht“.
String pantryDetails(PantryItem item) {
  final amount = item.quantity > 0
      ? Quantities.formatAmount(Amount(item.quantity), item.unit)
      : 'aufgebraucht';
  return [amount, if (item.location.isNotEmpty) item.location].join(' · ');
}

/// Vorratszeile: Name (Grundvorrat mit Pin), Menge und Lagerort, rechts das
/// Haltbarkeits-Badge. Überschrittenes Verbrauchsdatum ist rot hinterlegt.
class PantryRow extends StatelessWidget {
  const PantryRow({
    super.key,
    required this.item,
    required this.today,
    this.onTap,
    this.onLongPress,
    this.actions,
  });

  final PantryItem item;
  final DateTime today;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final label = ExpiryLabels.of(item, today);
    final details = pantryDetails(item);
    final subtitle = label?.hint == null ? details : '$details\n${label!.hint}';

    final row = GroupRow(
      title: item.name,
      subtitle: subtitle,
      subtitleColor: label?.hint == null ? null : colors.warning,
      onTap: onTap,
      onLongPress: onLongPress,
      showChevron: false,
      customSemanticsActions: actions,
      semanticLabel: [
        item.name,
        if (item.staple) 'Immer im Haus',
        details,
        ?label?.spoken,
        ?label?.hint,
      ].join(', '),
      leading: item.staple
          ? Icon(Icons.push_pin_rounded, size: 14, color: colors.inkSecondary)
          : null,
      trailing: label == null ? null : StatusBadge.expiry(label),
      titleStyle: theme.textTheme.titleMedium,
      minHeight: 60,
    );
    if (label?.tone != BadgeTone.danger) return row;
    return ColoredBox(color: colors.errorSoft, child: row);
  }
}
