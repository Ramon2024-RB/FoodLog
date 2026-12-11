import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../app/app_scope.dart';
import '../../app/theme/foodlog_colors.dart';
import '../../data/app_database.dart';
import '../../data/backup_service.dart';
import '../../domain/german_dates.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/feedback.dart';
import '../../widgets/large_title_scaffold.dart';
import '../../widgets/surface_group.dart';

/// Ordner der Sicherheitskopien innerhalb des Dokumente-Ordners.
const String safetyCopyDirectoryName = 'safety_copies';

/// Backup erstellen (Teilen-Menü oder „Speichern unter …“) und
/// wiederherstellen (Dateiauswahl, Sicherheitskopie, Rückfrage).
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  BackupService? _service;
  List<SafetyCopy> _safetyCopies = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      final directory = await AppDatabase.directoryPath();
      final service = BackupService(
        directoryPath: directory,
        safetyDirectoryPath: p.join(directory, safetyCopyDirectoryName),
      )..discardStaleStaging();
      if (!mounted) return;
      setState(() {
        _service = service;
        _safetyCopies = service.safetyCopies();
      });
    } on Object catch (error) {
      debugPrint('FoodLog: Backup nicht vorbereitet – $error');
    }
  }

  /// Führt [action] mit Fortschrittsanzeige aus.
  Future<void> _withBusy(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    // Ein Bild zeichnen lassen, bevor die Arbeit beginnt.
    await Future<void>.delayed(const Duration(milliseconds: 16));
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Schreibt ein Backup in ein temporäres Verzeichnis und übergibt die
  /// Datei an [use]. Das Verzeichnis wird danach entfernt.
  Future<void> _withBackupFile(Future<void> Function(File file) use) async {
    final service = _service;
    if (service == null) return;
    final temp = await Directory.systemTemp.createTemp('foodlog_export_');
    try {
      final file = File(
        p.join(temp.path, BackupService.suggestedFileName(DateTime.now())),
      );
      try {
        final database = await AppDatabase.shared();
        if (!mounted) return;
        service.createFile(
          database,
          file.path,
          settings: AppScope.of(context).settings.toBackupJson(),
        );
      } on Object catch (error) {
        if (mounted) {
          showFailure(
            context,
            'Das Backup konnte nicht erstellt werden. Bitte versuche es noch '
            'einmal.',
            error: error,
          );
        }
        return;
      }
      if (mounted) await use(file);
    } finally {
      await temp.delete(recursive: true);
    }
  }

  Future<void> _share(Rect? origin) => _withBusy(
    () => _withBackupFile((file) async {
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: BackupService.mimeType)],
            sharePositionOrigin: origin,
          ),
        );
      } on Object catch (error) {
        if (mounted) {
          showFailure(
            context,
            'Das Teilen-Menü konnte nicht geöffnet werden. Bitte versuche es '
            'noch einmal.',
            error: error,
          );
        }
      }
    }),
  );

  Future<void> _saveAs() => _withBusy(
    () => _withBackupFile((file) async {
      try {
        // Der Dialog „Speichern unter …“ erwartet den Inhalt als Bytes.
        final target = await FilePicker.saveFile(
          dialogTitle: 'Backup speichern',
          fileName: p.basename(file.path),
          bytes: await file.readAsBytes(),
          mimeType: BackupService.mimeType,
        );
        if (target != null && mounted) {
          showMessage(context, 'Backup gespeichert');
        }
      } on Object catch (error) {
        if (mounted) {
          showFailure(
            context,
            'Das Backup konnte nicht gespeichert werden. Bitte versuche es '
            'noch einmal.',
            error: error,
          );
        }
      }
    }),
  );

  Future<void> _pickAndRestore() async {
    final service = _service;
    if (service == null || _busy) return;
    final PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(dialogTitle: 'Backup auswählen');
    } on Object catch (error) {
      if (mounted) {
        showFailure(
          context,
          'Die Dateiauswahl konnte nicht geöffnet werden.',
          error: error,
        );
      }
      return;
    }
    if (picked == null || !mounted) return;
    final file = picked;
    await _readAndRestore(() async {
      final path = file.path;
      if (path != null) return service.read(path);
      // Ohne lokalen Pfad wird die Datei gestreamt zwischengespeichert.
      final temp = await Directory.systemTemp.createTemp('foodlog_import_');
      try {
        final copy = File(p.join(temp.path, 'backup.$_extension'));
        final sink = copy.openWrite();
        await sink.addStream(file.readAsByteStream());
        await sink.close();
        return service.read(copy.path);
      } finally {
        await temp.delete(recursive: true);
      }
    });
  }

  static const String _extension = BackupService.fileExtension;

  /// Liest ein Backup mit Fortschrittsanzeige, fragt nach und stellt es
  /// wieder her. Wird abgebrochen, werden die entpackten Dateien entfernt.
  Future<void> _readAndRestore(Future<BackupContents> Function() read) async {
    BackupContents? contents;
    await _withBusy(() async {
      try {
        contents = await read();
      } on BackupException catch (error) {
        if (mounted) showMessage(context, error.message);
      } on Object catch (error) {
        if (mounted) {
          showFailure(
            context,
            'Die Datei konnte nicht gelesen werden.',
            error: error,
          );
        }
      }
    });
    final loaded = contents;
    if (loaded == null) return;
    if (!mounted) {
      loaded.discard();
      return;
    }
    await _confirmAndRestore(loaded);
  }

  Future<void> _restoreSafetyCopy(SafetyCopy copy) async {
    final service = _service;
    if (service == null || _busy) return;
    await _readAndRestore(() async => service.read(copy.file.path));
  }

  Future<void> _confirmAndRestore(BackupContents contents) async {
    final created = contents.createdAt;
    final confirmed = await confirmDialog(
      context,
      title: 'Daten ersetzen?',
      message: [
        if (created != null)
          'Backup vom ${GermanDates.numericWithYear(created)} mit '
              '${contents.recipeCount} '
              '${contents.recipeCount == 1 ? 'Rezept' : 'Rezepten'}.',
        'Alle Daten auf diesem Gerät werden durch das Backup ersetzt. Vorher '
            'legt FoodLog eine Sicherheitskopie an.',
      ].join('\n\n'),
      confirmLabel: 'Ersetzen',
      destructive: true,
    );
    if (!confirmed || !mounted) {
      contents.discard();
      return;
    }
    await _withBusy(() => _restore(contents));
  }

  Future<void> _restore(BackupContents contents) async {
    final service = _service!;
    final controller = AppScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Lässt sich die bisherige Datenbank nicht öffnen (z. B. nach einem
    // Migrationsfehler), wird trotzdem wiederhergestellt; vorher sichert
    // FoodLog die Dateien unverändert als Rohkopie.
    AppDatabase? current;
    try {
      current = await AppDatabase.shared();
    } on Object catch (error) {
      debugPrint('FoodLog: Bisherige Datenbank nicht geöffnet – $error');
    }
    try {
      final restored = await service.restore(
        contents,
        current: current,
        settings: controller.settings.toBackupJson(),
      );
      AppDatabase.adoptShared(restored);
      await controller.settings.applyBackup(contents.settings);
    } on BackupException catch (error) {
      // Die bisherige Verbindung ist geschlossen; der vorherige Stand liegt
      // wieder auf dem Gerät und wird neu geöffnet. Alle Seiten werden neu
      // aufgebaut, damit keine mehr die geschlossene Verbindung nutzt.
      _reopenDatabase();
      _refreshSafetyCopies();
      controller.rebuildAll();
      if (mounted) showMessage(context, error.message);
      return;
    } on Object catch (error) {
      _reopenDatabase();
      _refreshSafetyCopies();
      controller.rebuildAll();
      if (mounted) {
        showFailure(
          context,
          'Das Backup konnte nicht wiederhergestellt werden.',
          error: error,
        );
      }
      return;
    }
    navigator.popUntil((route) => route.isFirst);
    controller.rebuildAll();
    messenger.showSnackBar(
      const SnackBar(content: Text('Backup wiederhergestellt')),
    );
  }

  void _reopenDatabase() {
    try {
      AppDatabase.adoptShared(
        AppDatabase.openInDirectory(_service!.directoryPath),
      );
    } on Object catch (error) {
      // Der nächste Zugriff (z. B. „Erneut versuchen“) öffnet neu.
      debugPrint('FoodLog: Datenbank nicht wieder geöffnet – $error');
      AppDatabase.forgetShared();
    }
  }

  void _refreshSafetyCopies() {
    final service = _service;
    if (service == null || !mounted) return;
    setState(() => _safetyCopies = service.safetyCopies());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    final ready = _service != null && !_busy;

    return Stack(
      children: [
        LargeTitleScaffold(
          title: 'Backup',
          leading: const BackButton(),
          slivers: [
            SliverList.list(
              children: [
                _BackupCard(
                  icon: Icons.upload_file_rounded,
                  title: 'Backup erstellen',
                  text:
                      'Sichert Rezepte, Fotos, Vorrat, Einkaufsliste, '
                      'Essensplan und Einstellungen in einer Datei (.foodlog).',
                  children: [
                    Builder(
                      builder: (buttonContext) => FilledButton.icon(
                        onPressed: ready
                            ? () {
                                final box =
                                    buttonContext.findRenderObject()
                                        as RenderBox?;
                                _share(
                                  box == null
                                      ? null
                                      : box.localToGlobal(Offset.zero) &
                                            box.size,
                                );
                              }
                            : null,
                        icon: const Icon(Icons.ios_share_rounded),
                        label: const Text('Teilen / Sichern'),
                      ),
                    ),
                    FilledButton.icon(
                      style: tonalButtonStyle(context),
                      onPressed: ready ? _saveAs : null,
                      icon: const Icon(Icons.save_alt_rounded),
                      label: const Text('Speichern unter …'),
                    ),
                  ],
                ),
                _BackupCard(
                  icon: Icons.settings_backup_restore_rounded,
                  title: 'Wiederherstellen',
                  text:
                      'Ersetzt alle Daten auf diesem Gerät durch ein Backup. '
                      'Vorher wird noch einmal nachgefragt.',
                  children: [
                    FilledButton.icon(
                      style: tonalButtonStyle(context),
                      onPressed: ready ? _pickAndRestore : null,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: const Text('Backup auswählen'),
                    ),
                  ],
                ),
                if (_safetyCopies.isNotEmpty) ...[
                  const GroupSectionTitle(title: 'Sicherheitskopien'),
                  SurfaceGroup(
                    children: [
                      for (final copy in _safetyCopies)
                        GroupRow(
                          icon: Icons.history_rounded,
                          title:
                              'Stand vom '
                              '${GermanDates.numericWithYear(copy.createdAt)}',
                          subtitle:
                              '${copy.createdAt.hour.toString().padLeft(2, '0')}:'
                              '${copy.createdAt.minute.toString().padLeft(2, '0')} Uhr',
                          onTap: ready ? () => _restoreSafetyCopy(copy) : null,
                        ),
                    ],
                  ),
                  const GroupFooter(
                    'Vor jedem Wiederherstellen sichert FoodLog den bisherigen '
                    'Stand. Die letzten drei Kopien bleiben erhalten.',
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: colors.inkSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Backups sind nicht verschlüsselt. Bewahre sie '
                          'sorgfältig auf.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.inkSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        if (_busy)
          Positioned.fill(
            child: ColoredBox(
              color: colors.scrim,
              child: Center(
                child: Semantics(
                  label: 'Bitte warten',
                  child: const CircularProgressIndicator(),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Karte mit Symbol, Titel, Erklärung und Buttons.
class _BackupCard extends StatelessWidget {
  const _BackupCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = FoodLogColors.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: colors.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.inkSecondary,
            ),
          ),
          for (final child in children) ...[const SizedBox(height: 10), child],
        ],
      ),
    );
  }
}
