import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import '../domain/expiry_labels.dart';

/// Kleines Badge (`labelSmall`, Innenabstand 3/8, `pill`).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.text,
    required this.tone,
    this.semanticLabel,
  });

  /// Badge für eine Haltbarkeitsangabe.
  StatusBadge.expiry(ExpiryLabel label, {Key? key})
    : this(
        key: key,
        text: label.text,
        tone: label.tone,
        semanticLabel: label.spoken,
      );

  final String text;
  final BadgeTone tone;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final (Color? background, Color foreground) = switch (tone) {
      BadgeTone.danger => (colors.error, colors.onError),
      BadgeTone.error => (colors.errorSoft, colors.error),
      BadgeTone.warning => (colors.warningSoft, colors.warning),
      BadgeTone.neutral => (null, colors.inkSecondary),
    };

    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        decoration: background == null
            ? null
            : BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(FoodLogRadius.pill),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tone == BadgeTone.danger) ...[
              Icon(Icons.dangerous_rounded, size: 14, color: foreground),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge „Heute“ (`primarySoft`/`onPrimarySoft`).
class TodayBadge extends StatelessWidget {
  const TodayBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
      decoration: BoxDecoration(
        color: colors.primarySoft,
        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
      ),
      child: Text(
        'Heute',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: colors.onPrimarySoft),
      ),
    );
  }
}
