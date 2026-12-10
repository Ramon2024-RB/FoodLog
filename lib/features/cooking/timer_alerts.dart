import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../data/app_settings.dart';

/// Stand der Erlaubnis für Mitteilungen.
enum AlertPermission {
  /// Noch nicht gefragt; das geschieht beim ersten Timer.
  notAsked,
  allowed,
  denied,
}

/// Lokale Mitteilungen für abgelaufene Kochtimer.
abstract interface class TimerAlerts {
  Future<AlertPermission> permission();

  /// Fragt beim ersten Timer-Start nach der Erlaubnis. Liefert `true`, wenn
  /// Mitteilungen erlaubt sind.
  Future<bool> prepare();

  /// Plant eine Mitteilung zum Zeitpunkt [at] – auch bei gesperrtem
  /// Bildschirm.
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  });

  Future<void> cancel(int id);

  /// Öffnet die Einstellungen der App im System.
  Future<void> openSystemSettings();
}

/// Mitteilungen über `flutter_local_notifications`. Sie werden nur auf dem
/// Gerät geplant; es gibt keinen Server und keinen Push-Dienst.
class LocalTimerAlerts implements TimerAlerts {
  LocalTimerAlerts(this.settings);

  final AppSettings settings;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _system = MethodChannel('foodlog/system');
  bool _initialized = false;

  static const NotificationDetails _details = NotificationDetails(
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
    android: AndroidNotificationDetails(
      'cooking_timers',
      'Kochtimer',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<bool> _initialize() async {
    if (_initialized) return true;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          // Die Erlaubnis wird erst beim ersten Timer erfragt, nie beim
          // Start der App.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _initialized = true;
    } on Exception catch (error) {
      debugPrint('FoodLog: Mitteilungen nicht verfügbar – $error');
    }
    return _initialized;
  }

  @override
  Future<AlertPermission> permission() async {
    if (!settings.notificationsRequested) return AlertPermission.notAsked;
    if (!await _initialize()) return AlertPermission.denied;
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final options = await ios.checkPermissions();
        return options?.isEnabled == true
            ? AlertPermission.allowed
            : AlertPermission.denied;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final enabled = await android?.areNotificationsEnabled();
      return enabled == true ? AlertPermission.allowed : AlertPermission.denied;
    } on Exception catch (error) {
      debugPrint('FoodLog: Erlaubnis nicht prüfbar – $error');
      return AlertPermission.denied;
    }
  }

  @override
  Future<bool> prepare() async {
    if (!await _initialize()) return false;
    if (settings.notificationsRequested) {
      return await permission() == AlertPermission.allowed;
    }
    try {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted =
          await ios?.requestPermissions(alert: true, sound: true) ??
          await android?.requestNotificationsPermission() ??
          false;
      await settings.markNotificationsRequested();
      return granted;
    } on Exception catch (error) {
      debugPrint('FoodLog: Erlaubnis nicht erfragt – $error');
      return false;
    }
  }

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    if (!await _initialize()) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on Exception catch (error) {
      debugPrint('FoodLog: Mitteilung nicht geplant – $error');
    }
  }

  @override
  Future<void> cancel(int id) async {
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: id);
    } on Exception catch (error) {
      debugPrint('FoodLog: Mitteilung nicht entfernt – $error');
    }
  }

  @override
  Future<void> openSystemSettings() async {
    try {
      await _system.invokeMethod<void>('openSettings');
    } on Exception catch (error) {
      debugPrint('FoodLog: Einstellungen nicht geöffnet – $error');
    }
  }
}
