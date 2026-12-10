import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Zusätzliche Wischaktion von links, z. B. „Aufgebraucht“.
class SwipeAction {
  const SwipeAction({
    required this.label,
    required this.icon,
    required this.onSwipe,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSwipe;
}

/// Zeile mit „Wischen zum Löschen“ von rechts (ohne Rückfrage; Rückgängig
/// bietet der Aufrufer per SnackBar an) und optional einer Aktion von links.
class SwipeRow extends StatelessWidget {
  const SwipeRow({
    required super.key,
    required this.child,
    required this.onDelete,
    this.deleteLabel = 'Löschen',
    this.startAction,
  });

  final Widget child;
  final VoidCallback onDelete;
  final String deleteLabel;
  final SwipeAction? startAction;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final start = startAction;

    Widget background(
      Color color,
      Color foreground,
      IconData icon,
      String label,
      Alignment alignment,
    ) {
      return Container(
        color: color,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: foreground),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: foreground),
            ),
          ],
        ),
      );
    }

    final deleteBackground = background(
      colors.error,
      colors.onError,
      Icons.delete_outline_rounded,
      deleteLabel,
      Alignment.centerRight,
    );

    return Dismissible(
      key: key!,
      direction: start == null
          ? DismissDirection.endToStart
          : DismissDirection.horizontal,
      movementDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      resizeDuration: reduceMotion ? null : const Duration(milliseconds: 250),
      background: start == null
          ? deleteBackground
          : background(
              colors.primary,
              colors.onPrimary,
              start.icon,
              start.label,
              Alignment.centerLeft,
            ),
      secondaryBackground: start == null ? null : deleteBackground,
      onDismissed: (direction) {
        if (direction == DismissDirection.startToEnd && start != null) {
          start.onSwipe();
        } else {
          onDelete();
        }
      },
      child: child,
    );
  }
}
