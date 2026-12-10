import 'package:material_ui/material_ui.dart';

import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import '../meal_planner/meal_planner_page.dart';
import '../pantry/staples_page.dart';
import '../recipes/folders_page.dart';
import 'backup_page.dart';
import 'settings_page.dart';

/// Tab „Mehr“: Küche, Daten und App.
class MorePage extends StatelessWidget {
  const MorePage({super.key, required this.scrollController});

  final ScrollController scrollController;

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return LargeTitleScaffold(
      title: 'Mehr',
      controller: scrollController,
      slivers: [
        SliverList.list(
          children: [
            const GroupSectionTitle(title: 'Küche'),
            SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.calendar_month_rounded,
                  title: 'Essensplan',
                  subtitle: 'Mittag und Abend für die ganze Woche',
                  onTap: () => openMealPlanner(context),
                ),
                GroupRow(
                  icon: Icons.push_pin_rounded,
                  title: 'Immer im Haus',
                  subtitle: 'Grundvorrat festlegen, der nie ausgehen soll',
                  onTap: () => _open(context, const StaplesPage()),
                ),
                GroupRow(
                  icon: Icons.folder_rounded,
                  title: 'Rezeptordner',
                  subtitle: 'Ordner anlegen, umbenennen und sortieren',
                  onTap: () => _open(context, const FoldersPage()),
                ),
              ],
            ),
            const GroupSectionTitle(title: 'Daten'),
            SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.inventory_2_rounded,
                  title: 'Backup',
                  subtitle:
                      'Alles inklusive Fotos sichern und wiederherstellen',
                  onTap: () => _open(context, const BackupPage()),
                ),
              ],
            ),
            const GroupSectionTitle(title: 'App'),
            SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.settings_rounded,
                  title: 'Einstellungen',
                  subtitle: 'Darstellung, Timer, Datenschutz',
                  onTap: () => _open(context, const SettingsPage()),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
