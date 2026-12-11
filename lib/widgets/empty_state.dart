import 'package:material_ui/material_ui.dart';

import '../app/theme/foodlog_colors.dart';
import 'feedback.dart';

/// Leerer Zustand mit Kreis-Symbol, Titel, Text und optionaler Aktion.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 56, color: colors.onPrimarySoft),
                ),
              ),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 24),
                ...actions,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Keine Treffer für eine Suche.
class NoResultsState extends StatelessWidget {
  const NoResultsState({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = FoodLogColors.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.search_rounded,
              size: 48,
              color: colors.inkSecondary.withValues(alpha: 0.4),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Keine Treffer für „$query“.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge
                ?.copyWith(color: colors.inkSecondary),
          ),
        ],
      ),
    );
  }
}

/// Ladefehler mit „Erneut versuchen“.
class LoadErrorState extends StatelessWidget {
  const LoadErrorState({
    super.key,
    required this.text,
    required this.onRetry,
    this.error,
  });

  final String text;
  final VoidCallback onRetry;

  /// Ursache des Ladefehlers. Bei bekannten Ursachen (neuere Datenversion,
  /// fehlgeschlagene Übernahme) ersetzt eine passende Meldung [text].
  final Object? error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              describeLoadError(error) ?? text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Erneut versuchen'),
            ),
          ],
        ),
      ),
    );
  }
}
