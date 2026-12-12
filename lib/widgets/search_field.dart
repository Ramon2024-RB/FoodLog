import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';

/// Rundes Suchfeld mit Lösch-Symbol (Höhe 44, scrollt mit dem Inhalt).
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.autofocus = false,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 4),
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final bool autofocus;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    return Padding(
      padding: margin,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(FoodLogRadius.pill),
          boxShadow: colors.shadowCard,
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            ExcludeSemantics(
              child: Icon(
                Icons.search_rounded,
                size: 18,
                color: colors.inkSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                autofocus: autofocus,
                textInputAction: TextInputAction.search,
                style: theme.textTheme.bodyLarge,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: hintText,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            // Zählt zum Textfeld: „Suche löschen“ lässt die Tastatur offen.
            TextFieldTapRegion(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  if (controller.text.isEmpty) {
                    return const SizedBox(width: 12);
                  }

                  return IconButton(
                    tooltip: 'Suche löschen',
                    icon: Icon(
                      Icons.cancel_rounded,
                      size: 18,
                      color: colors.inkSecondary,
                    ),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
