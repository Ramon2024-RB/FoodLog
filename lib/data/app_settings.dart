import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Darstellung: wie das System, immer hell oder immer dunkel.
enum Appearance {
  system('System'),
  light('Hell'),
  dark('Dunkel');

  const Appearance(this.label);

  final String label;

  static Appearance fromKey(Object? key) => Appearance.values.firstWhere(
    (value) => value.name == key,
    orElse: () => Appearance.system,
  );
}

/// Einstellungen der App, lokal als JSON-Datei neben der Datenbank.
///
/// Die Datei ist Teil des Backups. Gerätebezogene Angaben (z. B. ob die
/// Erlaubnis für Mitteilungen schon erfragt wurde) gehören nicht ins Backup
/// und bleiben beim Wiederherstellen erhalten.
class AppSettings extends ChangeNotifier {
  AppSettings({this.file});

  /// Dateiname im Dokumente-Ordner der App.
  static const String fileName = 'foodlog_settings.json';

  /// Ohne Datei werden Änderungen nur im Speicher gehalten (Tests).
  final File? file;

  Appearance _appearance = Appearance.system;
  bool _gettingStartedHidden = false;
  bool _gettingStartedCompleted = false;
  bool _planHintSeen = false;
  bool _notificationsRequested = false;
  List<String> _recentRecipeIds = const [];

  /// Höchstzahl gemerkter zuletzt geänderter Rezepte.
  static const int recentRecipeLimit = 10;

  Appearance get appearance => _appearance;

  /// Die Willkommenskarte (erste Schritte) auf „Heute“ wurde ausgeblendet.
  bool get gettingStartedHidden => _gettingStartedHidden;

  /// Die Abschlussmeldung „Alles bereit“ wurde schon einmal gezeigt.
  bool get gettingStartedCompleted => _gettingStartedCompleted;

  /// Der einmalige Hinweis „Tippe auf +“ im Essensplan wurde gezeigt.
  bool get planHintSeen => _planHintSeen;

  /// Die Erlaubnis für Mitteilungen wurde auf diesem Gerät erfragt.
  bool get notificationsRequested => _notificationsRequested;

  /// Zuletzt angelegte oder bearbeitete Rezepte, neueste zuerst.
  List<String> get recentRecipeIds => _recentRecipeIds;

  /// Lädt die Einstellungen aus [directoryPath]; fehlt die Datei oder ist
  /// sie unlesbar, gelten die Standardwerte.
  static Future<AppSettings> load(String directoryPath) async {
    final settings = AppSettings(file: File(p.join(directoryPath, fileName)));
    await settings.reload();
    return settings;
  }

  /// Liest die Datei erneut, z. B. nach dem Wiederherstellen eines Backups.
  Future<void> reload() async {
    final source = file;
    if (source == null || !await source.exists()) return;
    try {
      final json = jsonDecode(await source.readAsString());
      if (json is Map<String, Object?>) {
        _apply(json, includeDevice: true);
        notifyListeners();
      }
    } on Object catch (error) {
      // Unlesbare oder unerwartete Einstellungen dürfen den Start nicht
      // verhindern: FoodLog startet dann mit den Standardwerten.
      debugPrint('FoodLog: Einstellungen nicht lesbar – $error');
      _apply(const {}, includeDevice: true);
      notifyListeners();
    }
  }

  void _apply(Map<String, Object?> json, {required bool includeDevice}) {
    _appearance = Appearance.fromKey(json['appearance']);
    _gettingStartedHidden = json['gettingStartedHidden'] == true;
    _gettingStartedCompleted = json['gettingStartedCompleted'] == true;
    _planHintSeen = json['planHintSeen'] == true;
    final recent = json['recentRecipeIds'];
    _recentRecipeIds = recent is List
        ? recent.whereType<String>().take(recentRecipeLimit).toList()
        : const [];
    if (includeDevice) {
      _notificationsRequested = json['notificationsRequested'] == true;
    }
  }

  /// Einstellungen für das Backup (ohne gerätebezogene Angaben).
  Map<String, Object?> toBackupJson() => {
    'appearance': _appearance.name,
    'gettingStartedHidden': _gettingStartedHidden,
    'gettingStartedCompleted': _gettingStartedCompleted,
    'planHintSeen': _planHintSeen,
    'recentRecipeIds': _recentRecipeIds,
  };

  Map<String, Object?> _toJson() => {
    ...toBackupJson(),
    'notificationsRequested': _notificationsRequested,
  };

  /// Übernimmt die Einstellungen aus einem Backup.
  Future<void> applyBackup(Map<String, Object?> json) async {
    _apply(json, includeDevice: false);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final target = file;
    if (target == null) return;
    await target.writeAsString(jsonEncode(_toJson()), flush: true);
  }

  Future<void> _update(VoidCallback change) async {
    change();
    notifyListeners();
    try {
      await _save();
    } on FileSystemException catch (error) {
      debugPrint('FoodLog: Einstellungen nicht gespeichert – $error');
    }
  }

  Future<void> setAppearance(Appearance value) =>
      _update(() => _appearance = value);

  Future<void> hideGettingStarted() =>
      _update(() => _gettingStartedHidden = true);

  Future<void> markGettingStartedCompleted() =>
      _update(() => _gettingStartedCompleted = true);

  Future<void> markPlanHintSeen() => _update(() => _planHintSeen = true);

  /// Merkt ein angelegtes oder bearbeitetes Rezept für „Zuletzt geändert“.
  Future<void> noteRecipeChanged(String id) => _update(
    () => _recentRecipeIds = [
      id,
      ..._recentRecipeIds.where((other) => other != id),
    ].take(recentRecipeLimit).toList(),
  );

  Future<void> markNotificationsRequested() =>
      _update(() => _notificationsRequested = true);
}
