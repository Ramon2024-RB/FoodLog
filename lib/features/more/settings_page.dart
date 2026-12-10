import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/app_scope.dart';
import '../../app/legal_info.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/app_settings.dart';
import '../cooking/timer_alerts.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';
import 'backup_page.dart';
import 'privacy_policy_page.dart';

/// Einstellungen: Darstellung, Kochtimer, Siri & Kurzbefehle, Datenschutz,
/// Hinweis und „Über FoodLog“.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final AppLifecycleListener _lifecycle;
  AlertPermission? _permission;
  String? _version;

  @override
  void initState() {
    super.initState();
    // Nach der Rückkehr aus den iPhone-Einstellungen neu prüfen.
    _lifecycle = AppLifecycleListener(onResume: _loadPermission);
    _loadPermission();
    _loadVersion();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _loadPermission() async {
    final permission = await AppScope.of(context).timerAlerts.permission();
    if (mounted) setState(() => _permission = permission);
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    } on Object catch (error) {
      debugPrint('FoodLog: Version nicht lesbar – $error');
    }
  }

  Future<void> _copyEmail() async {
    await Clipboard.setData(const ClipboardData(text: LegalInfo.email));
    if (mounted) showMessage(context, 'E-Mail-Adresse kopiert');
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final settings = controller.settings;
    final colors = FoodLogColors.of(context);

    return LargeTitleScaffold(
      title: 'Einstellungen',
      leading: const BackButton(),
      slivers: [
        SliverList.list(
          children: [
            const GroupSectionTitle(title: 'Darstellung'),
            ListenableBuilder(
              listenable: settings,
              builder: (context, _) => SurfaceGroup(
                dividerIndent: 16,
                children: [
                  for (final appearance in Appearance.values)
                    Semantics(
                      selected: settings.appearance == appearance,
                      inMutuallyExclusiveGroup: true,
                      child: GroupRow(
                        title: appearance.label,
                        showChevron: false,
                        minHeight: 52,
                        onTap: () => settings.setAppearance(appearance),
                        trailing: settings.appearance == appearance
                            ? Icon(Icons.check_rounded, color: colors.primary)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const GroupFooter(
              'Bei „System“ folgt FoodLog der Einstellung deines iPhones.',
            ),
            const GroupSectionTitle(title: 'Kochtimer'),
            SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.notifications_rounded,
                  title: 'Mitteilungen',
                  subtitle: switch (_permission) {
                    null => ' ',
                    AlertPermission.notAsked =>
                      'Werden beim ersten Timer erfragt',
                    AlertPermission.allowed => 'Erlaubt',
                    AlertPermission.denied =>
                      'Aus – in den iPhone-Einstellungen änderbar',
                  },
                  onTap: _permission == AlertPermission.denied
                      ? controller.timerAlerts.openSystemSettings
                      : null,
                ),
              ],
            ),
            const GroupSectionTitle(title: 'Siri & Kurzbefehle'),
            const SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.add_shopping_cart_rounded,
                  title: '„Zur FoodLog Einkaufsliste hinzufügen“',
                  subtitle: 'Siri fragt, was auf die Liste soll',
                  showChevron: false,
                ),
                GroupRow(
                  icon: Icons.playlist_add_rounded,
                  title: '„FoodLog Einkaufsliste ergänzen“',
                  subtitle: 'Mehrere Artikel auf einmal möglich',
                  showChevron: false,
                ),
                GroupRow(
                  icon: Icons.shopping_cart_rounded,
                  title: '„FoodLog Einkaufsliste öffnen“',
                  subtitle: 'Öffnet den Einkauf',
                  showChevron: false,
                ),
              ],
            ),
            const GroupFooter(
              'Sag „Hey Siri“ und einen dieser Sätze. Nenne ruhig mehrere '
              'Artikel, z. B. „Milch, 2 Eier und Tomaten“ – Siri trägt sie '
              'ein, ohne FoodLog zu öffnen. Alle Kurzbefehle findest du auch '
              'in der Kurzbefehle-App.',
            ),
            const GroupSectionTitle(title: 'Datenschutz'),
            SurfaceGroup(
              children: [
                const GroupRow(
                  icon: Icons.lock_rounded,
                  title: 'Alle Daten bleiben auf diesem Gerät',
                ),
                GroupRow(
                  icon: Icons.inventory_2_rounded,
                  title: 'Regelmäßig sichern',
                  onTap: () => _open(const BackupPage()),
                ),
                GroupRow(
                  icon: Icons.privacy_tip_rounded,
                  title: 'Datenschutzerklärung',
                  onTap: () => _open(const PrivacyPolicyPage()),
                ),
              ],
            ),
            const GroupFooter(
              'FoodLog speichert Rezepte, Fotos, Vorrat, Einkaufsliste und '
              'Essensplan ausschließlich auf diesem iPhone. Es gibt kein Konto, '
              'keine Cloud, keine Werbung und kein Tracking. Spracheingaben '
              'werden nur auf dem Gerät erkannt.\n\nDa keine Cloud-Kopie '
              'existiert, gehen die Daten beim Löschen der App oder Verlust des '
              'Geräts verloren. Erstelle deshalb regelmäßig ein Backup unter '
              'Mehr → Backup.',
            ),
            const GroupSectionTitle(title: 'Hinweis'),
            const GroupFooter(
              'Die Angaben zur Haltbarkeit ersetzen nicht die eigene Prüfung '
              'der Lebensmittel.',
            ),
            const GroupSectionTitle(title: 'Über FoodLog'),
            SurfaceGroup(
              children: [
                GroupRow(
                  icon: Icons.info_rounded,
                  title: 'Version',
                  value: _version ?? '',
                ),
                GroupRow(
                  icon: Icons.description_rounded,
                  title: 'Lizenzen',
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'FoodLog',
                    applicationVersion: _version,
                  ),
                ),
                GroupRow(
                  icon: Icons.mail_rounded,
                  title: 'Kontakt',
                  subtitle: LegalInfo.email,
                  onTap: _copyEmail,
                  trailing: Icon(
                    Icons.copy_rounded,
                    size: 20,
                    color: colors.inkSecondary,
                  ),
                  showChevron: false,
                  semanticLabel:
                      'Kontakt, ${LegalInfo.email}, Adresse kopieren',
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
