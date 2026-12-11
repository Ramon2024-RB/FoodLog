import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'surface_group.dart';

/// Leerer Abschnitt innerhalb einer Seite: Karte mit Icon-Kachel 44 und
/// Erklärtext, darunter optional ein Button oder als letzte Zeile eine
/// [GroupLinkRow].
class EmptyCard extends StatelessWidget {
  const EmptyCard({
    super.key,
    required this.icon,
    required this.text,
    this.tone = IconTileTone.primary,
    this.action,
    this.link,
  });

  final IconData icon;
  final String text;
  final IconTileTone tone;

  /// Optionaler Tonal-Button unter dem Text (Einzug 56).
  final Widget? action;

  /// Optionale Link-Zeile am Kartenende.
  final GroupLinkRow? link;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        decoration: colors.card(),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconTile(
                          icon: icon,
                          size: 44,
                          radius: FoodLogRadius.tile,
                          tone: tone,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            text,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.inkSecondary),
                          ),
                        ),
                      ],
                    ),
                    if (action != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 56, top: 12),
                        child: action,
                      ),
                  ],
                ),
              ),
              if (link != null) ...[
                const Divider(
                  height: 1,
                  indent: SurfaceGroup.linkDividerIndent,
                ),
                link!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
