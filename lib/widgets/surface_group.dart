import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Ab dieser Schriftskalierung stehen Zusatzangaben unter dem Titel statt
/// rechts daneben.
const double stackedLayoutTextScale = 1.35;

/// `true`, wenn die Schrift so groß ist, dass Zeilen untereinander
/// angeordnet werden.
bool useStackedLayout(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > stackedLayoutTextScale;

/// Abschnittstitel über einer Gruppe, z. B. „Läuft bald ab“.
class GroupSectionTitle extends StatelessWidget {
  const GroupSectionTitle({
    super.key,
    required this.title,
    this.color,
    this.trailing,
  });

  final String title;
  final Color? color;

  /// Optionaler Zusatz rechts, z. B. ein Badge „Heute“.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(color: color ?? colors.inkSecondary),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Gruppen-Karte mit Trennlinien zwischen den Zeilen.
class SurfaceGroup extends StatelessWidget {
  const SurfaceGroup({
    super.key,
    required this.children,
    this.dividerIndent = 60,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsetsGeometry margin;

  /// Einzug der Trennlinie vor einer [GroupLinkRow].
  static const double linkDividerIndent = 16;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Padding(
      padding: margin,
      child: Container(
        decoration: colors.card(),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                // Eine Link-Zeile am Ende („Alle anzeigen“) wird mit
                // kurzem Einzug abgetrennt.
                if (i > 0)
                  Divider(
                    indent: children[i] is GroupLinkRow
                        ? linkDividerIndent
                        : dividerIndent,
                    height: 1,
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Farbton einer [IconTile].
enum IconTileTone {
  /// `primarySoft` mit Icon in `onPrimarySoft` (Standard).
  primary,

  /// `herbSoft` mit Icon in `herb` für „erledigt“ bzw. „vorhanden“.
  herb,
}

/// Icon-Kachel (Standard 32 × 32, Radius 10) in `primarySoft` bzw.
/// `herbSoft`.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    this.size = 32,
    this.iconSize,
    this.radius = FoodLogRadius.s,
    this.tone = IconTileTone.primary,
  });

  final IconData icon;
  final double size;

  /// Ohne Angabe 20, bei Kacheln ab 44 pt 22.
  final double? iconSize;
  final double radius;
  final IconTileTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final (background, foreground) = switch (tone) {
      IconTileTone.primary => (colors.primarySoft, colors.onPrimarySoft),
      IconTileTone.herb => (colors.herbSoft, colors.herb),
    };

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Icon(
          icon,
          size: iconSize ?? (size >= 44 ? 22 : 20),
          color: foreground,
        ),
      ),
    );
  }
}

/// Zeile einer Gruppe mit Icon-Kachel bzw. eigenem Anfang, Titel,
/// Untertitel, Zusatzangabe und Chevron.
///
/// [value] ist eine kurze Angabe rechts (z. B. Anzahl oder „4 Port.“); bei
/// großer Schrift rückt sie unter den Titel. [trailing] ist ein Bedienelement
/// und bleibt rechts; mit [stackTrailing] rückt es bei großer Schrift
/// ebenfalls unter Titel und Untertitel (z. B. ein Badge).
class GroupRow extends StatelessWidget {
  const GroupRow({
    super.key,
    required this.title,
    this.subtitle,
    this.overline,
    this.icon,
    this.leading,
    this.value,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.showChevron = true,
    this.titleStyle,
    this.subtitleColor,
    this.semanticLabel,
    this.customSemanticsActions,
    this.minHeight = 60,
    this.titleMaxLines,
    this.stackTrailing = false,
    this.titlePrefix,
    this.note,
    this.noteColor,
  });

  final String title;
  final String? subtitle;

  /// Kleine Zeile über dem Titel, z. B. die Tageszeit „Mittag“.
  final String? overline;
  final IconData? icon;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showChevron;
  final TextStyle? titleStyle;
  final Color? subtitleColor;

  /// Ersetzt die zusammengesetzte VoiceOver-Beschreibung der Zeile.
  final String? semanticLabel;
  final Map<CustomSemanticsAction, VoidCallback>? customSemanticsActions;
  final double minHeight;
  final int? titleMaxLines;

  /// Bei großer Schrift steht [trailing] 6 pt unter Titel und Untertitel.
  final bool stackTrailing;

  /// Kleines Symbol vor dem Titel (z. B. eine Pinnadel); für VoiceOver
  /// ausgeblendet.
  final IconData? titlePrefix;

  /// Hinweiszeile unter dem Untertitel, z. B. „Oft noch gut – prüfen“.
  final String? note;
  final Color? noteColor;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);
    final start = leading ?? (icon == null ? null : IconTile(icon: icon!));
    final stacked = useStackedLayout(context);
    final trailingBelow = stacked && stackTrailing && trailing != null;
    final valueText = value == null
        ? null
        : Text(
            value!,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.inkSecondary,
            ),
          );

    final titleText = Text(
      title,
      maxLines: titleMaxLines,
      overflow: titleMaxLines == null ? null : TextOverflow.ellipsis,
      style: titleStyle ?? theme.textTheme.titleMedium,
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (overline != null)
          Text(
            overline!,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.inkSecondary,
            ),
          ),
        if (titlePrefix == null)
          titleText
        else
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(titlePrefix, size: 14, color: colors.inkSecondary),
              ),
              const SizedBox(width: 4),
              Flexible(child: titleText),
            ],
          ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: subtitleColor ?? colors.inkSecondary,
            ),
          ),
        if (note != null)
          Text(
            note!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: noteColor ?? colors.inkSecondary,
            ),
          ),
        if (stacked && valueText != null) ...[
          const SizedBox(height: 2),
          valueText,
        ],
        if (trailingBelow) ...[const SizedBox(height: 6), trailing!],
      ],
    );

    Widget row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Row(
          children: [
            if (start != null) ...[start, const SizedBox(width: 12)],
            Expanded(child: content),
            if (!stacked && valueText != null) ...[
              const SizedBox(width: 8),
              valueText,
            ],
            if (trailing != null && !trailingBelow) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
            if (showChevron && onTap != null) const ListChevron(),
          ],
        ),
      ),
    );

    if (onTap != null || onLongPress != null) {
      row = InkWell(onTap: onTap, onLongPress: onLongPress, child: row);
    }

    if (semanticLabel != null || customSemanticsActions != null) {
      row = Semantics(
        label: semanticLabel,
        button: onTap != null,
        excludeSemantics: semanticLabel != null && trailing == null,
        customSemanticsActions: customSemanticsActions,
        child: row,
      );
    } else {
      row = MergeSemantics(child: row);
    }

    return row;
  }
}

/// Chevron am Zeilenende.
class ListChevron extends StatelessWidget {
  const ListChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: FoodLogColors.of(context).inkSecondary.withValues(alpha: 0.5),
      ),
    );
  }
}

/// Erklärender Text unter einer Gruppe (13/400, Einzug 22).
class GroupFooter extends StatelessWidget {
  const GroupFooter(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: color ?? FoodLogColors.of(context).inkSecondary),
      ),
    );
  }
}

/// Link-Zeile am Gruppenende, z. B. „Alle anzeigen“.
class GroupLinkRow extends StatelessWidget {
  const GroupLinkRow({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.primary,
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.primary,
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
