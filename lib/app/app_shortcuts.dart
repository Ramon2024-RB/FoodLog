import 'package:flutter/services.dart';

import '../data/app_database.dart';
import 'app_scope.dart';
import 'app_tab.dart';

/// Verbindung zu den Siri-Kurzbefehlen (`ios/Runner/ShortcutBridge.swift`).
///
/// „Einkaufsliste öffnen“ wechselt zum Tab Einkauf – auch wenn die App erst
/// durch den Kurzbefehl gestartet wurde. Schreibt „Zur Einkaufsliste
/// hinzufügen“ bei geöffneter App in die Datenbank, laden alle Seiten neu.
class ShortcutLink {
  ShortcutLink(
    this.controller, {
    this.channel = const MethodChannel('foodlog/shortcuts'),
  });

  final AppController controller;
  final MethodChannel channel;

  /// Nimmt Aufrufe entgegen und holt einen Tab-Wunsch ab, der vor dem Start
  /// von Flutter eingegangen ist.
  Future<void> attach() async {
    channel.setMethodCallHandler(_handle);
    try {
      _open(await channel.invokeMethod<String>('takePendingTab'));
    } on MissingPluginException {
      // Andere Plattformen als iOS haben keine Kurzbefehle.
    }
  }

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'openTab':
        _open(call.arguments as String?);
        return true;
      case 'dataChanged':
        AppDatabase.notifyChanged();
        return true;
    }
    throw MissingPluginException('Unbekannter Aufruf ${call.method}');
  }

  void _open(String? name) {
    for (final tab in AppTab.values) {
      if (tab.name == name) controller.openTab(tab);
    }
  }
}
