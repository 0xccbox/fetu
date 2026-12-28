import 'dart:async';

import 'package:fetu/core/constants/settings_constants.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/features/connection/widgets/home_app_bar.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/models/update_manifest.dart';
import 'package:fetu/features/settings/services/app_update_checker.dart';
import 'package:fetu/features/settings/widgets/app_update_banner.dart';
import 'package:fetu/features/settings/widgets/app_update_sheet.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/test_storage.dart';
import '../../../helpers/update_test_helpers.dart';

class _WriteFailingStorage extends TestStorage {
  @override
  Future<void> write({required String key, required String value}) async {
    if (key == SettingsConstants.updateDismissedVersionStorageKey) {
      throw StateError('storage unavailable');
    }
    await super.write(key: key, value: value);
  }
}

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
      var fail = true;
      final source = ScriptedManifestSource(() async {
        if (fail) return null;
        return testManifest(version: '1.9.0');
      });
      final checker = AppUpdateChecker(
        currentVersionProvider: () => '1.8.10',
        signedManifestSource: source,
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
      expect(source.calls, 1);
      expect(controller.result.status, AppUpdateStatus.idle);
      await controller.checkInBackgroundIfDue();
      expect(source.calls, 1);

      // Через час фон повторяет попытку и находит новую версию.
      fail = false;
      now = now.add(const Duration(hours: 2));
      await controller.checkInBackgroundIfDue();
      expect(source.calls, 2);
      expect(controller.hasUpdate, isTrue);
      expect(controller.isSignatureVerified, isTrue);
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
      expect(source.calls, 2);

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
      final source = ScriptedManifestSource(
        () async => testManifest(version: '2.0.0'),
      );
      final controller = AppUpdateController(
        playBuild: true,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: source,
        ),
      );
      addTearDown(controller.dispose);

      await controller.checkInBackgroundIfDue();
      await controller.checkNow();
      expect(source.calls, 0);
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
          signedManifestSource: ScriptedManifestSource(
            () async => testManifest(version: '1.9.0'),
          ),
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

    test('фоновая и ручная проверки делят один запрос (A58)', () async {
      final pending = Completer<UpdateManifest?>();
      final source = ScriptedManifestSource(() => pending.future);
      final controller = AppUpdateController(
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: source,
        ),
      );
      addTearDown(controller.dispose);

      final background = controller.checkInBackgroundIfDue();
      await Future<void>.delayed(Duration.zero);
      final manual = controller.checkNow();
      await Future<void>.delayed(Duration.zero);
      expect(
        source.calls,
        1,
        reason: 'второго сетевого запроса быть не должно',
      );

      pending.complete(testManifest(version: '1.9.0'));
      final manualResult = await manual;
      await background;

      expect(manualResult.status, AppUpdateStatus.available);
      expect(manualResult.latestVersion, '1.9.0');
      expect(controller.result.latestVersion, '1.9.0');
      expect(source.calls, 1);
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
              signedManifestSource: ScriptedManifestSource(() async {
                calls++;
                return testManifest(version: '1.9.0');
              }),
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

    test('ошибка сохранения скрытия возвращает баннер (C44)', () async {
      final storage = _WriteFailingStorage();
      final controller = AppUpdateController(
        storage: storage,
        playBuild: false,
        checker: AppUpdateChecker(
          currentVersionProvider: () => '1.8.10',
          signedManifestSource: ScriptedManifestSource(
            () async => testManifest(version: '1.9.0'),
          ),
        ),
      );
      addTearDown(controller.dispose);
      await controller.checkNow();
      expect(controller.shouldShowBanner, isTrue);

      final saved = await controller.dismissBanner();

      expect(saved, isFalse);
      expect(controller.shouldShowBanner, isTrue);
      expect(
        await storage.read(
          key: SettingsConstants.updateDismissedVersionStorageKey,
        ),
        isNull,
      );
    });
  });
}
