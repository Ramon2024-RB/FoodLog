import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'floating_tab_bar.dart';
import 'nav_bar.dart';

/// Hauptseite mit großem, beim Scrollen einklappendem Titel.
class LargeTitleScaffold extends StatelessWidget {
  const LargeTitleScaffold({
    super.key,
    required this.title,
    required this.slivers,
    this.leading,
    this.actions = const [],
    this.controller,
    this.onRefresh,
  });

  final String title;
  final List<Widget> slivers;
  final Widget? leading;
  final List<Widget> actions;

  /// Erlaubt z. B. das Hochscrollen beim erneuten Tippen auf den Tab.
  final ScrollController? controller;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    Widget scrollView = CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverAppBar(
          pinned: true,
          leading: leading,
          automaticallyImplyLeading: leading != null,
          actions: [...actions, const SizedBox(width: 8)],
          backgroundColor: colors.background,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          expandedHeight: kToolbarHeight + _largeTitleHeight(context),
          flexibleSpace: _LargeTitleSpace(
            title: title,
            style: theme.textTheme.headlineLarge,
            collapsedStyle: theme.textTheme.titleLarge,
          ),
        ),
        ...slivers,
        SliverToBoxAdapter(
          child: SizedBox(height: tabContentBottomPadding(context)),
        ),
      ],
    );

    if (onRefresh != null) {
      scrollView = RefreshIndicator(onRefresh: onRefresh!, child: scrollView);
    }

    return Scaffold(body: scrollView);
  }
}

double _largeTitleHeight(BuildContext context) {
  return MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: navBarMaxTextScale)
              .scale(34) *
          1.15 +
      12;
}

/// Ausgeklappt: großer Titel linksbündig mit Einzug 20. Eingeklappt:
/// zentrierter Titel und eine feine Linie.
class _LargeTitleSpace extends StatelessWidget {
  const _LargeTitleSpace({
    required this.title,
    required this.style,
    required this.collapsedStyle,
  });

  final String title;
  final TextStyle? style;
  final TextStyle? collapsedStyle;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final colors = FoodLogColors.of(context);
    final topPadding = MediaQuery.paddingOf(context).top;

    var expanded = 1.0;

    if (settings != null) {
      final range = settings.maxExtent - settings.minExtent;
      expanded = range <= 0
          ? 0
          : ((settings.currentExtent - settings.minExtent) / range).clamp(
              0.0,
              1.0,
            );
    }

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: navBarMaxTextScale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.background,
          border: expanded < 0.05
              ? Border(bottom: BorderSide(color: colors.line))
              : null,
        ),
        child: Stack(
          children: [
            Positioned(
              top: topPadding,
              left: 72,
              right: 72,
              height: kToolbarHeight,
              child: ExcludeSemantics(
                excluding: expanded > 0.5,
                child: Opacity(
                  opacity: (1 - expanded * 3).clamp(0.0, 1.0),
                  child: Center(
                    child: Text(
                      title,
                      style: collapsedStyle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 6,
              child: ExcludeSemantics(
                excluding: expanded <= 0.5,
                child: Opacity(
                  opacity: expanded,
                  child: LargeTitleText(title, style: style),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
