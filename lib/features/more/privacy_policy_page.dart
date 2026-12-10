import 'package:material_ui/material_ui.dart';

import '../../app/privacy_policy.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../widgets/large_title_scaffold.dart';

/// Datenschutzerklärung in der App (wortgleich mit der veröffentlichten
/// Fassung).
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    return LargeTitleScaffold(
      title: 'Datenschutz',
      leading: const BackButton(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          sliver: SliverList.list(
            children: [
              Text(
                PrivacyPolicy.updated,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.inkSecondary,
                ),
              ),
              for (final section in PrivacyPolicy.sections) ...[
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(section.title, style: theme.textTheme.titleLarge),
                ),
                for (final paragraph in section.paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SelectableText(
                      paragraph,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
