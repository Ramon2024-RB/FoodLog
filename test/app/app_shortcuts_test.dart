import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/app_scope.dart';
import 'package:foodlog/app/app_shortcuts.dart';
import 'package:foodlog/app/app_tab.dart';
import 'package:foodlog/data/app_database.dart';
import 'package:foodlog/data/app_settings.dart';

import '../support/app_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('foodlog/shortcuts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late AppController controller;

  setUp(() {
    controller = AppController(
      settings: AppSettings(),
      timerAlerts: FakeTimerAlerts(),
      speechInput: FakeSpeechInput(),
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    controller.dispose();
  });

  Future<Object?> send(String method, [Object? arguments]) async {
    final reply = await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, arguments),
      ),
      null,
    );
    return const StandardMethodCodec().decodeEnvelope(reply!);
  }

  test('Tab-Wunsch vor dem Start öffnet die Einkaufsliste', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'takePendingTab' ? 'shopping' : null,
    );
    await ShortcutLink(controller).attach();
    expect(controller.tab.value, AppTab.shopping);
  });

  test('ohne Tab-Wunsch bleibt der aktuelle Tab', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await ShortcutLink(controller).attach();
    expect(controller.tab.value, AppTab.today);
  });

  test('„Einkaufsliste öffnen“ bei laufender App', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await ShortcutLink(controller).attach();

    expect(await send('openTab', 'shopping'), isTrue);
    expect(controller.tab.value, AppTab.shopping);
  });

  test('Änderungen durch Siri laden alle Seiten neu', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    await ShortcutLink(controller).attach();
    final before = AppDatabase.changes.value;

    expect(await send('dataChanged'), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(AppDatabase.changes.value, before + 1);
  });
}
