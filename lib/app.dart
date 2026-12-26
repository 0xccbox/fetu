import 'dart:async';

import 'package:fetu/core/app/app_messenger.dart';
import 'package:fetu/core/app/locale_resolution.dart';
import 'package:fetu/core/constants/app_constants.dart';
import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/core/di/modules/connection_fix_coordinator.dart';
import 'package:fetu/core/di/modules/network_restriction_coordinator.dart';
import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/screens/home_screen.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_health_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/settings/widgets/app_lock_screen.dart';
import 'package:fetu/features/settings/widgets/app_update_banner.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/tv_deep_link_coordinator.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Корневой виджет приложения Fetu.
class FetuApp extends StatefulWidget {
  /// Создаёт корневой экземляр [FetuApp].
  const FetuApp({super.key, this.initialIsTelevision = false});

  /// Признак Android TV, определённый до первого кадра.
  final bool initialIsTelevision;

  @override
  State<FetuApp> createState() => _FetuAppState();
}

class _FetuAppState extends State<FetuApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycleListener;
  TvDeepLinkCoordinator? _deepLinkCoordinator;
  Timer? _updateCheckTimer;
  late bool _isTelevision = widget.initialIsTelevision;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleListener = AppLifecycleListener(
      onResume: _handleResume,
      onHide: _handleAppHidden,
      onPause: _handleAppHidden,
    );
    if (sl.isRegistered<DeepLinkChannel>()) {
      _deepLinkCoordinator = TvDeepLinkCoordinator(
        channel: sl<DeepLinkChannel>(),
        navigatorKey: _navigatorKey,
      );
      unawaited(_deepLinkCoordinator!.start());
    }
    if (_isTelevision) {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
    } else {
      unawaited(_syncTvFocusHighlight());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (sl.isRegistered<SettingsController>() &&
          sl.isRegistered<AutoConnectCoordinator>()) {
        unawaited(sl<AutoConnectCoordinator>().runOnLaunchIfNeeded());
      }
      if (sl.isRegistered<AppUpdateController>() && !AppConstants.playBuild) {
        _updateCheckTimer = Timer(AppConstants.updateAutoCheckDelay, () {
          if (!mounted) return;
          unawaited(sl<AppUpdateController>().checkInBackgroundIfDue());
        });
      }
    });
  }

  Future<void> _syncTvFocusHighlight() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !sl.isRegistered<AndroidShellChannel>()) {
      return;
    }
    try {
      final isTv = await sl<AndroidShellChannel>().isTelevision();
      if (isTv && mounted) {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        setState(() => _isTelevision = true);
      }
    } on Object {
      // Определение ТВ недоступно — остаёмся в обычном сенсорном режиме.
    }
  }

  bool get _isLocked =>
      sl.isRegistered<AppLockController>() && sl<AppLockController>().locked;

  @override
  Future<bool> didPopRoute() async {
    // Пока приложение закрыто PIN, системный Back не должен снимать скрытый
    // экран под замком (иначе после ввода PIN пользователь окажется не там).
    return _isLocked && (_navigatorKey.currentState?.canPop() ?? false);
  }

  void _handleAppHidden() {
    if (sl.isRegistered<ConnectionController>()) {
      sl<ConnectionController>().setAppInForeground(false);
    }
    if (sl.isRegistered<AppLockController>()) {
      sl<AppLockController>().noteHidden();
    }
  }

  void _handleResume() {
    if (sl.isRegistered<ConnectionController>()) {
      sl<ConnectionController>().setAppInForeground(true);
    }
    if (sl.isRegistered<AppLockController>()) {
      sl<AppLockController>().noteResumed();
    }
    unawaited(_handleResumeAsync());
  }

  Future<void> _handleResumeAsync() async {
    if (sl.isRegistered<ConnectionController>()) {
      await sl<ConnectionController>().syncWithNativeState();
    }
    if (sl.isRegistered<StrictIsolationCoordinator>()) {
      sl<StrictIsolationCoordinator>().onAppResumed();
    }
    if (sl.isRegistered<ProvidersController>()) {
      unawaited(sl<ProvidersController>().checkAutoUpdatesIfDue());
    }
    if (sl.isRegistered<AppUpdateController>() && !AppConstants.playBuild) {
      unawaited(sl<AppUpdateController>().checkInBackgroundIfDue());
    }
  }

  @override
  void dispose() {
    _updateCheckTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_deepLinkCoordinator?.dispose());
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // ThemeController для переключения темы
        ChangeNotifierProvider<ThemeController>.value(
          value: sl<ThemeController>(),
        ),
        // SettingsController: язык, защита и ключи подписки (ФАЗА 10)
        ChangeNotifierProvider<SettingsController>.value(
          value: sl<SettingsController>(),
        ),
        // ConnectionController для управления VPN
        ChangeNotifierProvider<ConnectionController>.value(
          value: sl<ConnectionController>(),
        ),
        // Выбор протокола узла (Auto / конкретный канал)
        ChangeNotifierProvider<NodeProtocolPreferenceController>.value(
          value: sl<NodeProtocolPreferenceController>(),
        ),
        // SplitTunnelController для правил раздельного туннелирования
        ChangeNotifierProvider<SplitTunnelController>.value(
          value: sl<SplitTunnelController>(),
        ),
        // SubscriptionController для подписки и кабинета провайдера
        ChangeNotifierProvider<SubscriptionController>.value(
          value: sl<SubscriptionController>(),
        ),
        // ProvidersController: основной и дополнительные провайдеры на главном экране
        ChangeNotifierProvider<ProvidersController>.value(
          value: sl<ProvidersController>(),
        ),
        // ServerListController для измерения пинга (кэш 5 мин) и умного выбора
        ChangeNotifierProvider<ServerListController>.value(
          value: sl<ServerListController>(),
        ),
        // Проверка доступности серверов по кнопке (без обновления подписки)
        if (sl.isRegistered<ServerHealthController>())
          ChangeNotifierProvider<ServerHealthController>.value(
            value: sl<ServerHealthController>(),
          ),
        // NetworkRoamingController для адаптации к Wi-Fi и сотовой связи
        if (sl.isRegistered<NetworkRoamingController>())
          ChangeNotifierProvider<NetworkRoamingController>.value(
            value: sl<NetworkRoamingController>(),
          ),
        // DiagnosticsController для панели диагностики в настройках (ФАЗА 10)
        ChangeNotifierProvider<DiagnosticsController>.value(
          value: sl<DiagnosticsController>(),
        ),
        if (sl.isRegistered<CaptivePortalCoordinator>())
          ChangeNotifierProvider<CaptivePortalCoordinator>.value(
            value: sl<CaptivePortalCoordinator>(),
          ),
        if (sl.isRegistered<NetworkRestrictionCoordinator>())
          ChangeNotifierProvider<NetworkRestrictionCoordinator>.value(
            value: sl<NetworkRestrictionCoordinator>(),
          ),
        if (sl.isRegistered<ConnectionFixCoordinator>())
          ChangeNotifierProvider<ConnectionFixCoordinator>.value(
            value: sl<ConnectionFixCoordinator>(),
          ),
        if (sl.isRegistered<ProtectionTemplateController>())
          ChangeNotifierProvider<ProtectionTemplateController>.value(
            value: sl<ProtectionTemplateController>(),
          ),
        if (sl.isRegistered<StrictIsolationCoordinator>())
          ChangeNotifierProvider<StrictIsolationCoordinator>.value(
            value: sl<StrictIsolationCoordinator>(),
          ),
        // Статус системной блокировки Android (Always-on VPN) для настроек
        if (sl.isRegistered<SystemLockdownController>())
          ChangeNotifierProvider<SystemLockdownController>.value(
            value: sl<SystemLockdownController>(),
          ),
        if (sl.isRegistered<AppUpdateController>())
          ChangeNotifierProvider<AppUpdateController>.value(
            value: sl<AppUpdateController>(),
          ),
        if (sl.isRegistered<AppLockController>())
          ChangeNotifierProvider<AppLockController>.value(
            value: sl<AppLockController>(),
          ),
        if (sl.isRegistered<AppResetCoordinator>())
          ChangeNotifierProvider<AppResetCoordinator>.value(
            value: sl<AppResetCoordinator>(),
          ),
      ],
      child: Builder(
        builder: (context) {
          final themeMode = context.select<ThemeController, ThemeMode>(
            (t) => t.flutterThemeMode,
          );
          final appSettings =
              context.select<SettingsController, ({AppLanguageMode language})>(
            (s) => (language: s.language),
          );

          return MaterialApp(
            navigatorKey: _navigatorKey,
            scaffoldMessengerKey: appScaffoldMessengerKey,
            title: 'Fetu',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const AppScrollBehavior(),
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: themeMode,
            // Локализация RU/EN/UR/TR/FA/AR/KK (AGENTS.md, правило 14): язык системы или
            // ручной выбор в настройках; неизвестная локаль — русский.
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: _localeFor(appSettings.language),
            localeListResolutionCallback: resolveFetuLocale,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              final hideInRecents = context.select(
                (AppLockController? controller) =>
                    controller?.settings.hideInRecents ?? false,
              );
              final locked = context.select(
                (AppLockController? controller) => controller?.locked ?? false,
              );
              // Микроуведомления живут внутри рамки и под замком приложения:
              // на широком окне они не растягиваются, а экран блокировки их скрывает.
              Widget content = AppFrame(
                child: AppNoticeHost(child: child),
              );
              if (hideInRecents) {
                content = FetuSensitiveContent(child: content);
              }
              if (locked) {
                content = Stack(
                  fit: StackFit.expand,
                  children: [
                    // Offstage скрывает картинку и нажатия, но не фокус:
                    // иначе клавиатура/пульт могли бы управлять скрытым UI.
                    Offstage(
                      child: ExcludeFocus(child: content),
                    ),
                    const _AppLockOverlay(),
                  ],
                );
              }
              if (_isTelevision) {
                content = MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    navigationMode: NavigationMode.directional,
                  ),
                  child: content,
                );
              }
              return Shortcuts(
                shortcuts: const <ShortcutActivator, Intent>{
                  SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.gameButtonA):
                      ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.numpadEnter):
                      ActivateIntent(),
                  SingleActivator(LogicalKeyboardKey.goBack): DismissIntent(),
                  SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
                },
                child: Actions(
                  actions: <Type, Action<Intent>>{
                    DismissIntent:
                        _RootDismissAction(_navigatorKey, locked: locked),
                  },
                  child: content,
                ),
              );
            },
            // Один интерфейс для всех: приложение сразу открывает главный экран.
            home: const _HomeEntry(),
          );
        },
      ),
    );
  }
}

/// Точка входа на главный экран с ненавязчивым уведомлением об обновлении.
class _HomeEntry extends StatelessWidget {
  const _HomeEntry();

  @override
  Widget build(BuildContext context) {
    final hasUpdate = context.select(
      (AppUpdateController? controller) => controller?.hasUpdate ?? false,
    );
    return HomeScreen(
      bottomBanner: const AppUpdateBanner(),
      settingsHasUpdate: hasUpdate,
    );
  }
}

/// Экран блокировки поверх приложения.
///
/// Живёт внутри собственного [Overlay], потому что `builder` MaterialApp
/// находится выше навигатора: без Overlay подсказки и всплывающие элементы
/// PIN-клавиатуры падали бы с ошибкой «No Overlay widget found».
class _AppLockOverlay extends StatefulWidget {
  const _AppLockOverlay();

  @override
  State<_AppLockOverlay> createState() => _AppLockOverlayState();
}

class _AppLockOverlayState extends State<_AppLockOverlay> {
  late final OverlayEntry _entry = OverlayEntry(
    opaque: true,
    builder: (_) => const AppLockScreen(),
  );

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Overlay(initialEntries: <OverlayEntry>[_entry]);
}

/// Явный выбор языка из настроек; null — следовать системе.
Locale? _localeFor(AppLanguageMode language) => switch (language) {
      AppLanguageMode.system => null,
      AppLanguageMode.ru => const Locale('ru'),
      AppLanguageMode.en => const Locale('en'),
      AppLanguageMode.ur => const Locale('ur'),
      AppLanguageMode.tr => const Locale('tr'),
      AppLanguageMode.fa => const Locale('fa'),
      AppLanguageMode.ar => const Locale('ar'),
      AppLanguageMode.kk => const Locale('kk'),
    };

/// Обрабатывает системный `DismissIntent` (Back / Escape) только при наличии
/// верхнего экрана в стеке навигатора и только когда приложение не закрыто
/// экраном блокировки: иначе Back/Escape снимал бы скрытый экран под PIN.
class _RootDismissAction extends DismissAction {
  _RootDismissAction(this._navigatorKey, {required this.locked});

  final GlobalKey<NavigatorState> _navigatorKey;
  final bool locked;

  @override
  bool isEnabled(DismissIntent intent) =>
      !locked && (_navigatorKey.currentState?.canPop() ?? false);

  @override
  Object? invoke(DismissIntent intent) {
    _navigatorKey.currentState?.maybePop();
    return null;
  }
}
