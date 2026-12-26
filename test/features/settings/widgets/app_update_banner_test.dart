import 'dart:async';
import 'dart:io';

import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/features/connection/widgets/home_app_bar.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';
import 'package:fetu/features/settings/widgets/app_update_banner.dart';
import 'package:fetu/features/settings/widgets/app_update_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';

SignedManifestSource _noManifest() =>
    SignedManifestSource(fetchBytes: (_, __) async => null);

Widget _host(Widget child, AppUpdateController controller) =>
    ChangeNotifierProvider<AppUpdateController>.value(
      value: controller,
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const [Locale('ru'), Locale('en')],
        locale: const Locale('ru'),
        home: Scaffold(
          appBar: const HomeAppBar(showSettingsBadge: true),
          body: const SizedBox.expand(),
          bottomNavigationBar: child,
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppUpdateController background check & banner', () {
    test('throttles background checks to 24h and suppresses offline errors',
        () async {
      final storage = TestStorage();
      var now = DateTime.utc(2026, 12, 26, 12);
      var calls = 0;
      var fail = true;
      final checker = AppUpdateChecker(
        currentVersionProvider: () => '1.8.10',
        signedManifestSource: _noManifest(),
        fetchJson: (_) async {
          calls++;
          if (fail) throw const HttpException('offline');
          return {
            'tag_name': 'v1.9.0',
            'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.9.0',
          };
        },
      );
      final controller = AppUpdateController(
        checker: checker,
        storage: storage,
        clock: () => now,
        playBuild: false,
      );
      addTearDown(controller.dispose);

      // Сбой в фоне не превращается в видимую ошибку и не спамит сеть.
      await controller.checkInBackgroundIfDue();
      expect(calls, 1);
      expect(controller.result.status, AppUpdateStatus.idle);
      await controller.checkInBackgroundIfDue();
      expect(calls, 1);

      // Через час фон повторяет попытку и находит новую версию.
      fail = false;
      now = now.add(const Duration(hours: 2));
      await controller.checkInBackgroundIfDue();
      expect(calls, 2);
      expect(controller.hasUpdate, isTrue);
      expect(controller.shouldShowBanner, isTrue);
      expect(
        await storage.read(
          key: SettingsConstants.updateLastCheckedAtStorageKey,
        ),
        isNotNull,
      );

      // Следующие 24 ч повторный запрос не делается.
      now = now.add(const Duration(hours: 6));
      await controller.checkInBackgroundIfDue();
      expect(calls, 2);

      // Отложенная версия больше не показывает баннер, но hasUpdate остаётся.
      await controller.dismissBanner();
      expect(controller.shouldShowBanner, isFalse);
      expect(controller.hasUpdate, isTrue);
      expect(
        await storage.read(
          key: SettingsConstants.updateDismissedVersionStorageKey,
        ),
        '1.9.0',
      );
    });

    test('Play build never checks GitHub or shows update banner', () async {
      var calls = 0;
      final controller = AppUpdateController(
        playBuild: true,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: _noManifest(),
          fetchJson: (_) async {
            calls++;
            return {'tag_name': 'v2.0.0'};
          },
        ),
      );
      addTearDown(controller.dispose);

      await controller.checkInBackgroundIfDue();
      await controller.checkNow();
      expect(calls, 0);
      expect(controller.hasUpdate, isFalse);
      expect(controller.shouldShowBanner, isFalse);
    });

    testWidgets('баннер показывает новую версию, открывает шторку и скрывается',
        (tester) async {
      tester.view.physicalSize = const Size(420, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final storage = TestStorage();
      final controller = AppUpdateController(
        storage: storage,
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: _noManifest(),
          fetchJson: (_) async => {
            'tag_name': 'v1.9.0',
            'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.9.0',
          },
        ),
      );
      addTearDown(controller.dispose);
      await controller.checkInBackgroundIfDue();

      await tester.pumpWidget(_host(const AppUpdateBanner(), controller));
      await tester.pumpAndSettle();

      final l10n =
          AppLocalizations.of(tester.element(find.byType(AppUpdateBanner)))!;
      expect(find.text(l10n.updateBannerTitle('1.9.0')), findsOneWidget);
      expect(find.text(l10n.updateBannerAction), findsOneWidget);

      await tester.tap(find.text(l10n.updateBannerAction));
      await tester.pumpAndSettle();

      expect(find.byType(AppUpdateSheet), findsOneWidget);
      expect(find.text(l10n.updateSheetTitle), findsOneWidget);
      expect(find.text(AppVersionResolver.version), findsOneWidget);
      expect(find.text('1.9.0'), findsOneWidget);
      expect(find.text(l10n.settingsUpdateDownload), findsOneWidget);

      // «Позже» закрывает шторку и скрывает баннер для версии 1.9.0.
      await tester.tap(find.text(l10n.updateSheetLater));
      await tester.pumpAndSettle();
      expect(find.byType(AppUpdateSheet), findsNothing);
      expect(find.text(l10n.updateBannerTitle('1.9.0')), findsNothing);
      expect(controller.hasUpdate, isTrue);
    });

    test('stale background check does not overwrite newer manual check',
        () async {
      final bgCompleter = Completer<Object?>();
      final manualCompleter = Completer<Object?>();
      var callIndex = 0;

      final controller = AppUpdateController(
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: _noManifest(),
          fetchJson: (_) {
            callIndex++;
            return callIndex == 1 ? bgCompleter.future : manualCompleter.future;
          },
        ),
      );
      addTearDown(controller.dispose);

      final bgFuture = controller.checkInBackgroundIfDue();
      await Future<void>.delayed(Duration.zero);
      final manualFuture = controller.checkNow();
      await Future<void>.delayed(Duration.zero);

      manualCompleter.complete({
        'tag_name': 'v2.0.0',
        'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v2.0.0',
      });
      await manualFuture;
      expect(controller.result.latestVersion, '2.0.0');

      // Запоздавший фоновый ответ не должен откатить результат к 1.9.0.
      bgCompleter.complete({
        'tag_name': 'v1.9.0',
        'html_url': 'https://github.com/0xccbox/fetu/releases/tag/v1.9.0',
      });
      await bgFuture;
      expect(controller.result.latestVersion, '2.0.0');
    });

    test(
        'clock rollback allows background check and state persists across restarts',
        () async {
      final storage = TestStorage();
      var now = DateTime.utc(2026, 12, 26, 12);
      var calls = 0;
      AppUpdateController makeController() => AppUpdateController(
            storage: storage,
            clock: () => now,
            playBuild: false,
            checker: AppUpdateChecker(
              currentVersionProvider: () => '1.8.10',
              signedManifestSource: _noManifest(),
              fetchJson: (_) async {
                calls++;
                return {
                  'tag_name': 'v1.9.0',
                  'html_url':
                      'https://github.com/0xccbox/fetu/releases/tag/v1.9.0',
                };
              },
            ),
          );

      final first = makeController();
      await first.checkInBackgroundIfDue();
      await first.dismissBanner();
      first.dispose();
      expect(calls, 1);

      // Новый экземпляр в пределах 24ч не перепроверяет и помнит скрытие 1.9.0.
      final second = makeController();
      now = now.add(const Duration(hours: 2));
      await second.checkInBackgroundIfDue();
      expect(calls, 1);
      await second.checkNow();
      expect(calls, 2);
      expect(second.shouldShowBanner, isFalse);

      // Откат часов назад не замораживает фоновую проверку навсегда.
      now = now.subtract(const Duration(days: 2));
      await second.checkInBackgroundIfDue();
      expect(calls, 3);
      second.dispose();
    });
  });
}
