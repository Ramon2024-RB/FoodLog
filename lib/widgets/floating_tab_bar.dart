import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

class FloatingTabItem {
  const FloatingTabItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Höhe der schwebenden Tab-Leiste.
const double floatingTabBarHeight = 64;

/// Größte Schriftskalierung in der Tab-Leiste.
const double tabBarMaxTextScale = 1.2;

/// Schwebende Tab-Leiste mit gleich breiten Zielen.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<FloatingTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final bottom = math.max(MediaQuery.paddingOf(context).bottom - 12, 12.0);

    // Beschriftungen wachsen nur begrenzt mit, damit die Leiste ihre Höhe
    // behält.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: tabBarMaxTextScale,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, bottom),
        child: Container(
          height: floatingTabBarHeight,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(FoodLogRadius.pill),
            boxShadow: colors.shadowFloating,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: Semantics(
                      selected: i == selectedIndex,
                      button: true,
                      label:
                          '${items[i].label}, Tab ${i + 1} von ${items.length}',
                      excludeSemantics: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(FoodLogRadius.pill),
                        onTap: () => onSelected(i),
                        child: _TabContent(
                          item: items[i],
                          selected: i == selectedIndex,
                        ),
                      ),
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

class _TabContent extends StatelessWidget {
  const _TabContent({required this.item, required this.selected});

  final FloatingTabItem item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final color = selected ? colors.primary : colors.inkSecondary;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(item.icon, color: color, size: 24),
        const SizedBox(height: 2),
        Text(
          item.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// Unterer Innenabstand für Inhalte unter der schwebenden Tab-Leiste.
///
/// Mit `Scaffold.extendBody` enthält der untere Innenabstand bereits die
/// Höhe der Tab-Leiste; auf Unterseiten ist es nur die sichere Zone.
double tabContentBottomPadding(BuildContext context) {
  return MediaQuery.paddingOf(context).bottom + 16;
}
