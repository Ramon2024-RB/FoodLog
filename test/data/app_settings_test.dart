import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_settings.dart';

/// Datei, die vorhanden ist, sich aber nicht lesen lässt.
class _UnreadableFile implements File {
  @override
  Future<bool> exists() async => true;

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      throw const FileSystemException('Keine Berechtigung');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('unlesbare Einstellungen: Start mit Standardwerten', () async {
    final settings = AppSettings(file: _UnreadableFile());
    await settings.reload();
    expect(settings.appearance, Appearance.system);
    expect(settings.gettingStartedHidden, isFalse);
  });

  test('beschädigte Einstellungsdatei: Start mit Standardwerten', () async {
    final directory = Directory.systemTemp.createTempSync('foodlog_settings_');
    addTearDown(() => directory.deleteSync(recursive: true));
    File('${directory.path}/${AppSettings.fileName}')
        .writeAsStringSync('{"appearance": "dark", kaputt');
    final settings = await AppSettings.load(directory.path);
    expect(settings.appearance, Appearance.system);
  });
}
