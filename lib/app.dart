import 'dart:async';

import 'package:fetu/core/di/modules/auto_connect_coordinator.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/di/service_locator.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/screens/home_screen.dart';
import 'package:fetu/features/diagnostics/controllers/diagnostics_controller.dart';
import 'package:fetu/features/onboarding/screens/mode_selection_screen.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/settings/controllers/app_update_controller.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/models/app_language_mode.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/widgets/tv_deep_link_coordinator.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _FetuAppState extends State<FetuApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycleListener;
  TvDeepLinkCoordinator? _deepLinkCoordinator;
  late bool _isTelevision = widget.initialIsTelevision;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: _handleResume,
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
          sl<SettingsController>().isModeSelected &&
          sl.isRegistered<AutoConnectCoordinator>()) {
        unawaited(sl<AutoConnectCoordinator>().runOnLaunchIfNeeded());
      }
    });
  }

  Future<void> _syncTvFocusHighlight() async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !sl.isRegistered<AndroidShellChannel>()) {
      return;
    }
    final isTv = await sl<AndroidShellChannel>().isTelevision();
    if (isTv && mounted) {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      setState(() => _isTelevision = true);
    }
  }

  void _handleResume() {
    unawaited(_handleResumeAsync());
  }

  Future<void> _handleResumeAsync() async {
    if (sl.isRegistered<ConnectionController>()) {
      await sl<ConnectionController>().syncWithNativeState();
    }
    if (sl.isRegistered<SettingsController>()) {
      // Нативный слой мог не ответить на вопрос про второе ядро при старте —
      // при возврате в приложение спрашиваем ещё раз.
      unawaited(sl<SettingsController>().refreshTunnelCoreAvailability());
    }
    if (sl.isRegistered<StrictIsolationCoordinator>()) {
      sl<StrictIsolationCoordinator>().onAppResumed();
    }
    if (sl.isRegistered<ProvidersController>()) {
      unawaited(sl<ProvidersController>().checkAutoUpdatesIfDue());
    }
  }

  @override
  void dispose() {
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
        // SettingsController: режим интерфейса + ключи подписки (ФАЗА 10)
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
        // NetworkRoamingController для адаптации к Wi-Fi и сотовой связи
        if (sl.isRegistered<NetworkRoamingController>())
          ChangeNotifierProvider<NetworkRoamingController>.value(
            value: sl<NetworkRoamingController>(),
          ),
        // DiagnosticsController для экрана диагностики (ФАЗА 10)
        ChangeNotifierProvider<DiagnosticsController>.value(
          value: sl<DiagnosticsController>(),
        ),
        if (sl.isRegistered<CaptivePortalCoordinator>())
          ChangeNotifierProvider<CaptivePortalCoordinator>.value(
            value: sl<CaptivePortalCoordinator>(),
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
      ],
      child: Builder(
        builder: (context) {
          final themeMode = context.select<ThemeController, ThemeMode>(
            (t) => t.flutterThemeMode,
          );
          final appSettings = context.select<SettingsController,
              ({AppLanguageMode language, bool isModeSelected})>(
            (s) => (language: s.language, isModeSelected: s.isModeSelected),
          );

          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'Fetu',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const AppScrollBehavior(),
            theme: lightTheme,
            darkTheme: darkTheme,
            themeMode: themeMode,
            // Локализация RU/EN (AGENTS.md, правило 14): язык системы или
            // ручной выбор в настройках; неизвестная локаль — русский.
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: _localeFor(appSettings.language),
            localeResolutionCallback: _resolveLocale,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              Widget content = AppFrame(child: child);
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
                    DismissIntent: _RootDismissAction(_navigatorKey),
                  },
                  child: content,
                ),
              );
            },
            // Первый запуск: экран выбора режима (правило 33).
            home: appSettings.isModeSelected
                ? const HomeScreen()
                : const ModeSelectionScreen(),
          );
        },
      ),
    );
  }
}

/// Явный выбор языка из настроек; null — следовать системе.
Locale? _localeFor(AppLanguageMode language) => switch (language) {
      AppLanguageMode.system => null,
      AppLanguageMode.ru => const Locale('ru'),
      AppLanguageMode.en => const Locale('en'),
    };

/// Выбирает локаль: язык системы, если он поддержан, иначе — русский.
Locale _resolveLocale(Locale? locale, Iterable<Locale> supported) {
  if (locale == null) return const Locale('ru');
  for (final candidate in supported) {
    if (candidate.languageCode == locale.languageCode) return candidate;
  }
  return const Locale('ru');
}

/// Обрабатывает системный `DismissIntent` (Back / Escape) только при наличии
/// верхнего экрана в стеке навигатора, не блокируя выход с корневого экрана.
class _RootDismissAction extends DismissAction {
  _RootDismissAction(this._navigatorKey);

  final GlobalKey<NavigatorState> _navigatorKey;

  @override
  bool isEnabled(DismissIntent intent) =>
      _navigatorKey.currentState?.canPop() ?? false;

  @override
  Object? invoke(DismissIntent intent) {
    _navigatorKey.currentState?.maybePop();
    return null;
  }
}
