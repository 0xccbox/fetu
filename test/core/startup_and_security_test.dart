import 'package:fetu/core/app/startup_recovery_app.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/main.dart' show bootstrapFetuApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_secure_storage.dart';
import '../helpers/test_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    CoreEventLog.instance.resetAll();
    await GetIt.instance.reset();
  });

  group('CoreLogSanitizer & CoreEventLog', () {
    test(
        'удаляет IPv4, IPv6, домены, URL, email, UUID и секреты, сохраняя время',
        () {
      const raw = '13:45:00 ERROR [uuid:123e4567-e89b-12d3-a456-426614174000] '
          'dial tcp 203.0.113.42:443 [2001:db8::1]:8443 fe80::1 '
          'https://cdn.example.org/sub vless://abc@node1.vpn.example:443?pbk=pubKey1#MyNode '
          'secret=myPass123 Authorization: Bearer jwtTok99 {"password":"jsonSecret","token": "tok2"} '
          'alice@example.com alice@localhost host node1.vpn.example '
          'std::error ruleset ru-blocked.srs';
      final clean = CoreLogSanitizer.sanitize(raw, maxLength: 500);

      expect(clean, contains('13:45:00'));
      expect(clean, contains('ru-blocked.srs'));
      expect(clean, contains('std::error'));
      for (final secret in const [
        '203.0.113.42',
        '2001:db8::1',
        'fe80::1',
        'cdn.example.org',
        'node1.vpn.example',
        '123e4567-e89b-12d3-a456-426614174000',
        'myPass123',
        'jwtTok99',
        'jsonSecret',
        'tok2',
        'alice',
        'pubKey1',
        'MyNode',
      ]) {
        expect(clean, isNot(contains(secret)));
      }
      expect(clean, contains('[url]'));
      expect(clean, contains('[id]'));
      expect(clean, contains('[ip]'));
      expect(clean, contains('[ipv6]'));
      expect(clean, contains('[email]'));
      expect(clean, contains('secret=[redacted]'));
    });

    test('журнал исключает произвольный текст ядра и источника', () {
      final log = CoreEventLog();
      log.record('unlisted-source', CoreLogLevel.fatal, 'fixture-key');
      log.record('flutter', CoreLogLevel.error, 'fixture-key');
      log.record(
        'failover',
        CoreLogLevel.error,
        'channels_exhausted node=private-node',
      );
      log.recordCoreLine('error dial singlelabel:443 (fake-token)');
      log.recordInitFailure('fake-component', StateError('fixture-key'));
      expect(log.entries.map((entry) => entry.message), [
        'framework_error',
        'channels_exhausted',
        'core_error',
        'init_failed',
      ]);
      expect(log.startupWarnings, isEmpty);
    });

    test('recordInitFailure добавляет предупреждение старта без дублей', () {
      final log = CoreEventLog();
      log.recordInitFailure('settingsController', const FormatException('bad'));
      log.recordInitFailure('settingsController', const FormatException('bad'));

      expect(log.startupWarnings, ['settingsController']);
      expect(log.entries, hasLength(2));
      expect(log.entries.first.source, 'startup');
      expect(log.entries.first.level, CoreLogLevel.error);
    });

    test('recordSubsystemIssue принимает только коды из закрытого списка', () {
      final log = CoreEventLog();
      log.recordSubsystemIssue('storage_open_failed');
      log.recordSubsystemIssue(
        'device_id_read_failed',
        level: CoreLogLevel.warn,
      );
      log.recordSubsystemIssue('unknown_code_from_url_https://leak.example');
      log.recordSubsystemIssue('192.168.1.5 token=abc');

      expect(log.entries, hasLength(2));
      expect(log.entries[0].source, 'subsystem');
      expect(log.entries[0].message, 'storage_open_failed');
      expect(log.entries[0].level, CoreLogLevel.error);
      expect(log.entries[1].level, CoreLogLevel.warn);
    });

    test('recordSubsystemIssue схлопывает повторы одного кода в течение минуты',
        () {
      final log = CoreEventLog();
      final t0 = DateTime(2026, 12, 26, 12, 0, 0);
      log.recordSubsystemIssue('network_memory_save_failed', at: t0);
      log.recordSubsystemIssue(
        'network_memory_save_failed',
        at: t0.add(const Duration(seconds: 20)),
      );
      log.recordSubsystemIssue(
        'settings_rollback_failed',
        at: t0.add(const Duration(seconds: 21)),
      );
      log.recordSubsystemIssue(
        'network_memory_save_failed',
        at: t0.add(const Duration(seconds: 61)),
      );

      expect(log.entries.map((e) => e.message), [
        'network_memory_save_failed',
        'settings_rollback_failed',
        'network_memory_save_failed',
      ]);
    });
  });

  group('TunnelSessionMemory secure migration', () {
    test('переносит активную сессию из plaintext в SecureStorage и стирает old',
        () async {
      final legacy = TestStorage();
      final secure = SerializedSecureStorage(FakeSecureStorage());
      var compactions = 0;

      const node = ServerNode(
        id: 'secret-node',
        name: 'Frankfurt',
        countryCode: 'DE',
        address: '198.51.100.10',
        protocol: ProtocolType.vlessReality,
        config: {
          'port': 443,
          'uuid': '00000000-0000-0000-0000-000000000001',
          'public_key': 'secret-pbk',
        },
      );
      await TunnelSessionMemory(storage: legacy).save(
        const TunnelSessionRecord(node: node, candidates: [node]),
      );
      expect(await legacy.read(key: 'connection.active_session'), isNotNull);

      await TunnelSessionMemory.migrateLegacyPlaintext(
        legacy: legacy,
        secure: secure,
        compactLegacy: () async => compactions++,
      );

      expect(await legacy.read(key: 'connection.active_session'), isNull);
      expect(compactions, 1);

      final restored = await TunnelSessionMemory(storage: secure).load();
      expect(restored?.node.id, 'secret-node');
      expect(restored?.node.address, '198.51.100.10');
      expect(restored?.node.config['public_key'], 'secret-pbk');
    });
  });

  group('StartupRecoveryApp & bootstrapFetuApp', () {
    testWidgets(
        'показывает экран восстановления при сбое DI и поддерживает reset',
        (tester) async {
      Widget? launchedApp;
      var setupCalls = 0;
      var resetCalls = 0;

      await bootstrapFetuApp(
        setup: () async {
          setupCalls++;
          if (setupCalls == 1) {
            throw StateError('Hive lock error');
          }
        },
        resetStorage: () async => resetCalls++,
        appBuilder: (_) => const MaterialApp(home: Text('READY')),
        runAppFn: (app) => launchedApp = app,
      );

      expect(launchedApp, isA<StartupRecoveryApp>());
      expect(CoreEventLog.instance.entries.last.level, CoreLogLevel.fatal);

      await tester.pumpWidget(launchedApp!);
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(Scaffold));
      final l10n = AppLocalizations.of(context)!;
      expect(find.text(l10n.startupRecoveryTitle), findsOneWidget);
      expect(find.textContaining('StateError'), findsOneWidget);

      await tester.tap(find.text(l10n.startupRecoveryReset));
      await tester.pumpAndSettle();

      expect(resetCalls, 1);
      expect(setupCalls, 2);
      expect(launchedApp, isNot(isA<StartupRecoveryApp>()));
    });

    testWidgets(
        'сброс защищённого хранилища требует подтверждения и повторяет запуск',
        (tester) async {
      Widget? launchedApp;
      var setupCalls = 0;
      var secureResetCalls = 0;

      await bootstrapFetuApp(
        setup: () async {
          setupCalls++;
          if (setupCalls == 1) {
            throw StateError('Keystore invalidated');
          }
        },
        resetStorage: () async {},
        resetSecureStorage: () async {
          secureResetCalls++;
          return true;
        },
        appBuilder: (_) => const MaterialApp(home: Text('READY')),
        runAppFn: (app) => launchedApp = app,
      );

      expect(launchedApp, isA<StartupRecoveryApp>());
      await tester.pumpWidget(launchedApp!);
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(Scaffold));
      final l10n = AppLocalizations.of(context)!;
      expect(find.text(l10n.subProtectedResetAction), findsOneWidget);

      await tester.ensureVisible(find.text(l10n.subProtectedResetAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subProtectedResetAction));
      await tester.pumpAndSettle();
      expect(find.text(l10n.subProtectedResetTitle), findsOneWidget);
      await tester.tap(find.text(l10n.actionCancel));
      await tester.pumpAndSettle();
      expect(secureResetCalls, 0);
      expect(setupCalls, 1);

      await tester.ensureVisible(find.text(l10n.subProtectedResetAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subProtectedResetAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.subProtectedResetConfirm));
      await tester.pumpAndSettle();

      expect(secureResetCalls, 1);
      expect(setupCalls, 2);
      expect(launchedApp, isNot(isA<StartupRecoveryApp>()));
    });
  });
}
