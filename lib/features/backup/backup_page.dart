import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';

/// Datensicherung: alle Rezepte, Fotos, Vorrat und Einkaufsliste als
/// ZIP-Datei sichern und wieder einspielen.
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _busy = false;

  Future<void> _createBackup() async {
    await _run(() async {
      final documents = await getApplicationDocumentsDirectory();
      final bytes = BackupService.createArchive(documents);
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Datensicherung speichern',
        fileName: BackupService.suggestedFileName(DateTime.now()),
        bytes: Uint8List.fromList(bytes),
        mimeType: 'application/zip',
      );
      if (saved != null) {
        _showMessage('Datensicherung gespeichert.');
      }
    });
  }

  Future<void> _restoreBackup() async {
    await _run(() async {
      final file = await FilePicker.pickFile(
        dialogTitle: 'Datensicherung auswählen',
      );
      if (file == null) {
        return;
      }

      final contents = BackupService.parse(await file.readAsBytes());
      if (!mounted) {
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Datensicherung einspielen?'),
          content: Text(
            '${_describe(contents)}\n\n'
            'Alle Rezepte, Fotos, Vorräte und die Einkaufsliste auf diesem '
            'Gerät werden durch die Sicherung ersetzt.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Einspielen'),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        return;
      }

      final documents = await getApplicationDocumentsDirectory();
      await BackupService.restore(contents, documents);
      _showMessage('Datensicherung eingespielt.');
    });
  }

  String _describe(BackupContents contents) {
    final createdAt = contents.createdAt;
    final photos = contents.photos.length;
    final photoText = photos == 1 ? '1 Foto' : '$photos Fotos';
    if (createdAt == null) {
      return 'Sicherung mit $photoText.';
    }
    final date =
        '${createdAt.day.toString().padLeft(2, '0')}.'
        '${createdAt.month.toString().padLeft(2, '0')}.'
        '${createdAt.year}';
    return 'Sicherung vom $date mit $photoText.';
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
    } on BackupException catch (error) {
      _showMessage(error.message);
    } on Object {
      _showMessage('Die Aktion ist fehlgeschlagen. Bitte erneut versuchen.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Datensicherung')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Deine Rezepte, Fotos, Vorräte und die Einkaufsliste liegen nur '
              'auf diesem Gerät. Mit einer Sicherung kannst du sie auf ein '
              'neues Gerät übertragen oder später wiederherstellen.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                leading: const Icon(Icons.save_alt_outlined),
                title: const Text('Backup erstellen'),
                subtitle: const Text('Alle Daten als ZIP-Datei speichern'),
                onTap: _createBackup,
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.settings_backup_restore_outlined),
                title: const Text('Backup einspielen'),
                subtitle: const Text('Daten aus einer ZIP-Datei übernehmen'),
                onTap: _restoreBackup,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Die Sicherung ist nicht verschlüsselt. Bewahre sie an einem '
              'sicheren Ort auf.',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
