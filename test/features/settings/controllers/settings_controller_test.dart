import 'dart:async';

import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  group('SettingsController', () {
    test('до выбора: isModeSelected = false, режим по умолчанию simple',
        () async {
      final controller = SettingsController(
        service: SettingsService(storage: TestStorage()),
      );
      await controller.initialize();

      expect(controller.isModeSelected, isFalse);
      expect(controller.mode, UiExperienceMode.simple);
    });

    test('setMode сохраняет режим и уведомляет слушателей', () async {
      final storage = TestStorage();
      final controller = SettingsController(
        service: SettingsService(storage: storage),
      );
      await controller.initialize();

      var notified = 0;
      controller.addListener(() => notified++);

      await controller.setMode(UiExperienceMode.advanced);

      expect(controller.isModeSelected, isTrue);
      expect(controller.mode, UiExperienceMode.advanced);
      expect(notified, greaterThan(0));
      expect(
        await storage.read(key: 'fetu.settings.ui_experience_mode'),
        'advanced',
      );
    });

    test('повторная инициализация восстанавливает режим', () async {
      final storage = TestStorage();
      final first = SettingsController(
        service: SettingsService(storage: storage),
      );
      await first.setMode(UiExperienceMode.advanced);

      final second = SettingsController(
        service: SettingsService(storage: storage),
      );
      await second.initialize();

      expect(second.isModeSelected, isTrue);
      expect(second.mode, UiExperienceMode.advanced);
    });

    test('язык по умолчанию — системный', () async {
      final controller = SettingsController(
        service: SettingsService(storage: TestStorage()),
      );
      await controller.initialize();

      expect(controller.language, AppLanguageMode.system);
    });

    test('setLanguage сохраняет язык и уведомляет слушателей', () async {
      final storage = TestStorage();
      final controller = SettingsController(
        service: SettingsService(storage: storage),
      );
      await controller.initialize();

      var notified = 0;
      controller.addListener(() => notified++);

      await controller.setLanguage(AppLanguageMode.en);

      expect(controller.language, AppLanguageMode.en);
      expect(notified, greaterThan(0));
      expect(await storage.read(key: 'fetu.settings.ui_language'), 'en');
    });

    test('повторная инициализация восстанавливает язык', () async {
      final storage = TestStorage();
      final first = SettingsController(
        service: SettingsService(storage: storage),
      );
      await first.setLanguage(AppLanguageMode.ru);

      final second = SettingsController(
        service: SettingsService(storage: storage),
      );
      await second.initialize();

      expect(second.language, AppLanguageMode.ru);
    });

    test('Kill Switch отображает включение после подтверждения службы',
        () async {
      final received = Completer<bool>();
      final confirmation = Completer<void>();
      final controller = SettingsController(
        service: SettingsService(storage: TestStorage()),
        onKillSwitchApplied: (enabled) {
          received.complete(enabled);
          return confirmation.future;
        },
      );
      addTearDown(controller.dispose);
      final toggle = controller.setKillSwitch(true);

      expect(await received.future, isTrue);
      expect(controller.killSwitchEnabled, isFalse);
      expect(controller.killSwitchChangeInProgress, isTrue);
      confirmation.complete();
      await toggle;
      expect(controller.killSwitchEnabled, isTrue);
      expect(controller.killSwitchChangeInProgress, isFalse);
      expect(controller.killSwitchChangeFailed, isFalse);
    });

    test('при отказе службы сохраняет прежнее значение Kill Switch', () async {
      final settings = SettingsService(storage: TestStorage());
      await settings.saveKillSwitch(true);
      final controller = SettingsController(
        service: settings,
        onKillSwitchApplied: (_) async => throw StateError('apply failed'),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      await controller.setKillSwitch(false);

      expect(controller.killSwitchEnabled, isTrue);
      expect(await settings.loadKillSwitch(), isTrue);
      expect(controller.killSwitchChangeFailed, isTrue);
      expect(controller.killSwitchChangeInProgress, isFalse);
    });

    test('без поддержки службы Kill Switch заблокирован и не показывает Вкл',
        () async {
      final storage = TestStorage();
      final service = SettingsService(storage: storage);
      await service.saveKillSwitch(true);

      final controller = SettingsController(
        service: service,
        killSwitchSupported: () => false,
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      expect(controller.isKillSwitchSupported, isFalse);
      expect(controller.killSwitchEnabled, isFalse);
      expect(controller.effectiveKillSwitchEnabled, isFalse);

      await controller.setKillSwitch(true);
      expect(controller.killSwitchEnabled, isFalse);
      expect(controller.killSwitchChangeFailed, isTrue);

      await controller.setStrictIsolationEnabled(true);
      expect(controller.strictIsolationEnabled, isTrue);
      expect(controller.effectiveKillSwitchEnabled, isFalse);
      expect(controller.killSwitchChangeFailed, isFalse);
    });

    test('DNS: сбой применения не отменяет сохранённую настройку', () async {
      final storage = TestStorage();
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        onDnsApplied: (_) async => throw Exception('apply failed'),
      );
      await controller.initialize();

      await controller.setDnsSettings(
        const DnsSettings(
          presetId: DnsSettings.customPresetId,
          customAddress: 'https://dns.example/dns-query',
        ),
      );

      expect(controller.errorMessage, contains('сохранён'));
      final reopened = SettingsController(
        service: SettingsService(storage: storage),
      );
      await reopened.initialize();
      expect(
        reopened.dnsSettings.customAddress,
        'https://dns.example/dns-query',
      );
    });
  });
}
