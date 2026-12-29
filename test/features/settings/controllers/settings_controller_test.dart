import 'dart:async';

import 'package:fetu/core/storage/key_value_storage.dart';

import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/models/dns_settings.dart';
import 'package:fetu/features/settings/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

class _WriteFailingStorage implements KeyValueStorage {
  @override
  Future<String?> read({required String key}) async => null;

  @override
  Future<void> write({required String key, required String value}) =>
      Future<void>.error(StateError('storage unavailable'));

  @override
  Future<void> delete({required String key}) async {}
}

void main() {
  group('SettingsController', () {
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

    test('C22: сбой применения DNS откатывает настройку и в памяти, и в Hive',
        () async {
      final storage = TestStorage();
      final applied = <DnsSettings>[];
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        onDnsApplied: (settings) async {
          applied.add(settings);
          if (settings.customAddress == 'https://dns.example/dns-query') {
            throw Exception('apply failed');
          }
        },
      );
      await controller.initialize();
      applied.clear();

      await controller.setDnsSettings(
        const DnsSettings(
          presetId: DnsSettings.customPresetId,
          customAddress: 'https://dns.example/dns-query',
        ),
      );

      expect(controller.errorMessage, contains('возвращены прежние'));
      expect(controller.dnsSettings, const DnsSettings());
      // Туннелю повторно попросили применить прежние настройки.
      expect(applied.last, const DnsSettings());
      final reopened = SettingsController(
        service: SettingsService(storage: storage),
      );
      await reopened.initialize();
      expect(
        reopened.dnsSettings.customAddress,
        isNot('https://dns.example/dns-query'),
      );
    });

    test('C22: сбой применения IPv6 откатывает переключатель и Hive', () async {
      final storage = TestStorage();
      final applied = <bool>[];
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        onIpv6Applied: (enabled) async {
          applied.add(enabled);
          if (enabled) throw Exception('apply failed');
        },
      );
      await controller.initialize();
      applied.clear();

      await controller.setIpv6Enabled(true);

      expect(controller.ipv6Enabled, isFalse);
      expect(controller.errorMessage, contains('возвращена прежняя'));
      expect(applied, [true, false]);
      final reopened = SettingsController(
        service: SettingsService(storage: storage),
      );
      await reopened.initialize();
      expect(reopened.ipv6Enabled, isFalse);
    });

    test('сбой сохранения возвращает переключатели к прежним значениям',
        () async {
      final wifiChanges = <bool>[];
      final ipv6Applied = <bool>[];
      final controller = SettingsController(
        service: SettingsService(storage: _WriteFailingStorage()),
        onIpv6Applied: (enabled) async => ipv6Applied.add(enabled),
        onAutoConnectUntrustedWifiChanged: wifiChanges.add,
      );
      await controller.initialize();
      wifiChanges.clear();
      addTearDown(controller.dispose);

      await controller.setLanguage(AppLanguageMode.en);
      expect(controller.language, AppLanguageMode.system);
      expect(controller.errorMessage, isNotNull);

      await controller.setIpv6Enabled(true);
      expect(controller.ipv6Enabled, isFalse);
      expect(ipv6Applied, isEmpty);
      expect(controller.errorMessage, contains('IPv6'));

      await controller.setAutoConnectOnLaunch(true);
      expect(controller.autoConnectOnLaunch, isFalse);

      await controller.setAutoConnectUntrustedWifi(true);
      expect(controller.autoConnectUntrustedWifi, isFalse);
      expect(wifiChanges, isEmpty);

      await controller.setDnsSettings(
        const DnsSettings(
          presetId: DnsSettings.customPresetId,
          customAddress: 'https://dns.example/dns-query',
        ),
      );
      expect(controller.dnsSettings, const DnsSettings());
      expect(controller.errorMessage, contains('DNS'));
    });

    test('перекрывающиеся неудачные сохранения не восстанавливают лишнее',
        () async {
      final controller = SettingsController(
        service: SettingsService(storage: _WriteFailingStorage()),
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      await Future.wait([
        controller.setLanguage(AppLanguageMode.en),
        controller.setLanguage(AppLanguageMode.ru),
      ]);
      expect(controller.language, AppLanguageMode.system);

      await Future.wait([
        controller.setIpv6Enabled(true),
        controller.setIpv6Enabled(false),
      ]);
      expect(controller.ipv6Enabled, isFalse);

      await Future.wait([
        controller.setCellularStealthOnly(false),
        controller.setCellularStealthOnly(true),
      ]);
      expect(controller.cellularStealthOnly, isTrue);

      await Future.wait([
        controller.setDnsSettings(
          const DnsSettings(
            presetId: DnsSettings.customPresetId,
            customAddress: 'https://dns.example/dns-query',
          ),
        ),
        controller.setDnsSettings(const DnsSettings()),
      ]);
      expect(controller.dnsSettings, const DnsSettings());
    });

    test('долгое применение DNS не блокирует другие настройки', () async {
      final storage = TestStorage();
      final applyStarted = Completer<void>();
      final applyGate = Completer<void>();
      final controller = SettingsController(
        service: SettingsService(storage: storage),
        onDnsApplied: (_) async {
          applyStarted.complete();
          await applyGate.future;
        },
      );
      await controller.initialize();
      addTearDown(controller.dispose);

      final dnsFuture = controller.setDnsSettings(
        const DnsSettings(
          presetId: DnsSettings.customPresetId,
          customAddress: 'https://dns.example/dns-query',
        ),
      );
      await applyStarted.future;

      await controller.setLanguage(AppLanguageMode.en).timeout(
            const Duration(seconds: 1),
          );
      expect(controller.language, AppLanguageMode.en);
      expect(
        await storage.read(key: 'fetu.settings.ui_language'),
        'en',
      );

      applyGate.complete();
      await dnsFuture;
      expect(controller.errorMessage, isNull);
    });

    test('сотовый стелс включается по умолчанию и сохраняется', () async {
      final storage = TestStorage();
      final controller = SettingsController(
        service: SettingsService(storage: storage),
      );
      await controller.initialize();
      expect(controller.cellularStealthOnly, isTrue);

      await controller.setCellularStealthOnly(false);

      expect(controller.cellularStealthOnly, isFalse);
      expect(
        await storage.read(
          key: 'fetu.settings.cellular_stealth_only',
        ),
        'false',
      );
    });
  });
}
