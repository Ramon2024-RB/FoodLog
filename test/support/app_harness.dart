import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/app.dart';
import 'package:foodlog/app/app_scope.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/app_settings.dart';
import 'package:foodlog/features/cooking/timer_alerts.dart';
import 'package:material_ui/material_ui.dart';

/// Mitteilungen ohne Plattform: merkt sich nur die Aufrufe.
class FakeTimerAlerts implements TimerAlerts {
  AlertPermission state = AlertPermission.notAsked;
  int prepareCalls = 0;
  final List<int> scheduled = [];
  final List<int> cancelled = [];

  @override
  Future<AlertPermission> permission() async => state;

  @override
  Future<bool> prepare() async {
    prepareCalls++;
    state = AlertPermission.allowed;
    return true;
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async => scheduled.add(id);

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> openSystemSettings() async {}
}

/// Startet die App mit leerer Datenbank in einem eigenen Ordner.
class AppHarness {
  AppHarness._(this.directory, this.settings, this.alerts);

  final Directory directory;
  final AppSettings settings;
  final FakeTimerAlerts alerts;

  static AppHarness create({Appearance appearance = Appearance.light}) {
    final directory = Directory.systemTemp.createTempSync('foodlog_app_');
    AppDatabase.useDirectory(directory.path);
    final settings = AppSettings();
    settings.setAppearance(appearance);
    return AppHarness._(directory, settings, FakeTimerAlerts());
  }

  /// Datenbank für das Anlegen von Testdaten.
  Future<AppDatabase> database() => AppDatabase.shared();

  late final AppController controller = AppController(
    settings: settings,
    timerAlerts: alerts,
  );

  Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(FoodLogApp(controller: controller));
    await settle(tester);
  }

  /// Lässt Datenbankzugriffe und Animationen abschließen.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> dispose() async {
    final database = await AppDatabase.shared();
    database.close();
    AppDatabase.useDirectory(directory.path);
    directory.deleteSync(recursive: true);
  }
}
