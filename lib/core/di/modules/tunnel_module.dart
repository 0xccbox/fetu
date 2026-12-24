import 'dart:async';
import 'dart:ui' show VoidCallback;

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/di/modules/captive_portal_coordinator.dart';
import 'package:fetu/core/di/modules/connection_fix_actions.dart';
import 'package:fetu/core/di/modules/connection_fix_coordinator.dart';
import 'package:fetu/core/di/modules/network_restriction_coordinator.dart';
import 'package:fetu/core/di/modules/probe_urls_resolver.dart';
import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/core/di/modules/system_lockdown_controller.dart';
import 'package:fetu/core/di/provider_routing.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/core/network/heavy_traffic_probe.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/desktop_power_channel.dart';
import 'package:fetu/core/storage/hive_storage.dart';
import 'package:fetu/core/storage/key_value_storage.dart';
import 'package:fetu/core/storage/secure_subscription_storage.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/controllers/connection_controller.dart';
import 'package:fetu/features/connection/controllers/node_protocol_preference_controller.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/local_rule_set_ref.dart';
import 'package:fetu/features/connection/services/background_protection_service.dart';
import 'package:fetu/features/connection/services/network_change_watcher.dart';
import 'package:fetu/features/connection/services/tunnel_connectivity_verifier.dart';
import 'package:fetu/features/connection/services/tunnel_notification_payload.dart';
import 'package:fetu/features/connection/services/tunnel_quality_reporter.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/services/connection_fixer.dart';
import 'package:fetu/features/failover/services/failover_orchestrator.dart';
import 'package:fetu/features/failover/services/network_restriction_detector.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:fetu/features/servers/controllers/network_roaming_controller.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';
import 'package:fetu/features/servers/services/network_probe_service.dart';
import 'package:fetu/features/servers/services/network_profile_memory.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/settings/services/ux_terminology_translator.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/subscription/services/subscription_updater.dart';

import 'di_locale.dart';
import 'tunnel_startup_recovery.dart';

/// Регистрирует службу туннеля и контроллер подключения.
///
/// Связывает [VpnConnectionService] с failover, наблюдателем сети, памятью
/// сетевых профилей и маршрутизацией провайдера. Остальные зависимости
/// (наблюдатель сети, список серверов) читаются лениво — они регистрируются
/// позже, поэтому везде стоит проверка sl.isRegistered.
void registerTunnelServices() {
  // Фоновая защита VPN (Android: энергосбережение + вендорский автозапуск).
  sl.registerLazySingleton<BackgroundProtectionService>(
    () => BackgroundProtectionService(storage: sl<KeyValueStorage>()),
  );
  // Быстрые действия, живые данные шторки, плитка (Android).
  sl.registerLazySingleton<AndroidShellChannel>(AndroidShellChannel.new);
  final tunnelSubs = <StreamSubscription<Object?>>[];
  VoidCallback? settingsRefreshListener;
  VoidCallback? prefRefreshListener;

  sl.registerLazySingleton<TunnelSessionMemory>(
    () => TunnelSessionMemory(storage: _resolveSessionStorage()),
  );
  sl.registerLazySingleton<VpnConnectionService>(
    () {
      final realDelayProbe = RealDelayProbe(
        urlsProvider: resolveActiveHealthCheckUrls,
      );
      final heavyProbe = HeavyTrafficProbe();
      late final VpnConnectionService service;
      service = VpnConnectionService(
        routingSnapshotProvider: ProviderRouting.snapshotForActiveProvider,
        splitRulesProvider: () => sl<SplitTunnelController>().activeRules,
        ruleSetsProvider: () =>
            ProviderRouting.resolve(sl<VpnConnectionService>().routingNode)
                ?.activeRuleSets ??
            const <LocalRuleSetRef>[],
        killSwitchEnabled: () =>
            sl<SettingsController>().effectiveKillSwitchEnabled,
        notificationSession: (node) => TunnelNotificationPayload.encode(
          node: node,
          l10n: activeLocalizations(),
          languageTag: activeLanguageTag(),
          // Закреплённый вручную канал в шторке без метки «Авто».
          isAuto: !sl.isRegistered<NodeProtocolPreferenceController>() ||
              sl<NodeProtocolPreferenceController>().preferenceFor(node.id) ==
                  null,
          availableChannels: service.availableChannels,
        ),
        // Верификация реального трафика до показа «Подключено»: гонка нескольких
        // независимых endpoints (подписка + резервные), любой 204/200 = канал жив.
        // Если провайдер дал `heavy_check_urls`, канал подтверждается объёмом
        // скачанного: лёгкая проба проходит и через «замерзший» канал, который
        // отдаёт первые 14–24 КБ и замирает.
        connectivityVerifier: TunnelConnectivityVerifier(
          probe: (timeout) async {
            final heavyUrls = resolveActiveHeavyCheckUrls();
            if (heavyUrls.isNotEmpty) {
              final heavyOk = await TunnelConnectivityVerifier.raceProbes([
                for (final url in heavyUrls)
                  () => heavyProbe.probe(
                        url,
                        DiagnosticsConstants.heavyProbeTimeout,
                      ),
              ]);
              if (heavyOk) return true;
            }
            return TunnelConnectivityVerifier.raceProbes([
              for (final url in resolveActiveHealthCheckUrls())
                () async => await realDelayProbe.probe(url, timeout) != null,
            ]);
          },
        ),
        // Восстановление узла после рестарта приложения при живом VPN (зашифровано).
        sessionMemory: sl<TunnelSessionMemory>(),
        networkHintResolver: () async {
          final roaming = sl.isRegistered<NetworkRoamingController>()
              ? sl<NetworkRoamingController>()
              : null;
          var snapshot = roaming?.currentSnapshot;
          if (snapshot == null || snapshot.kind == NetworkKind.none) {
            snapshot = await sl<NetworkProfileMemory>().currentSnapshot();
          }
          await ProviderRouting.refreshBootstrapDns(snapshot);
          return ProviderRouting.hintFor(service.routingNode, snapshot);
        },
      );
      final failover = sl<FailoverOrchestrator>();
      // Смена языка интерфейса меняет подпись канала в шторке.
      settingsRefreshListener = service.refreshNotification;
      sl<SettingsController>().addListener(settingsRefreshListener!);
      // Качество канала (цвет таймера, задержка) и сообщения о failover в шторке.
      if (!sl.isRegistered<TunnelQualityReporter>()) {
        final reporter = TunnelQualityReporter(
          shell: sl<AndroidShellChannel>(),
          states: service.stateStream,
          currentState: () => service.currentState,
          latency: () => service.currentMetrics.latency,
          failovers: failover.failoverEvents,
          noticeText: (event) => UxTerminologyTranslator.failoverSwitchMessage(
            activeLocalizations(),
            event,
          ),
        )..start();
        sl.registerSingleton<TunnelQualityReporter>(
          reporter,
          dispose: (r) => r.dispose(),
        );
      }
      // Выбор канала сохраняется уже после живого переключения: обновляем шторку.
      if (sl.isRegistered<NodeProtocolPreferenceController>()) {
        prefRefreshListener = service.refreshNotification;
        sl<NodeProtocolPreferenceController>()
            .addListener(prefRefreshListener!);
      }
      failover.bindSwitchHandler(service.switchProtocol);
      failover.bindChannelSwitchHandler(service.switchChannel);
      failover.bindRelaySwitchHandler(service.switchToBackupRelay);
      failover.bindStealthEscalationHandler(service.escalateStealth);
      // «Тихая смерть сервера»: все каналы узла мертвы и подтверждены
      // канарейкой — честная ошибка вместо зелёного туннеля. Дальше
      // мониторинг не нужен: новый запуск failover сделает connect().
      failover.bindDeadEndHandler(() async {
        final exhaustedNode = failover.currentNode;
        if (exhaustedNode != null && sl.isRegistered<ServerListController>()) {
          unawaited(
            sl<ServerListController>().recordConnectionFailure(
              nodeId: exhaustedNode.id,
              nodeAddress: exhaustedNode.address,
            ),
          );
        }
        await service.handleChannelsExhausted();
        await failover.stop();
      });
      tunnelSubs.add(
        failover.failoverEvents.listen((event) {
          CoreEventLog.instance.record(
            'failover',
            CoreLogLevel.warn,
            '${event.fromProtocol.name} -> ${event.toProtocol.name} '
                '(${event.reason.name})',
          );
          // Штрафуем прежний протокол только при реальном сбое/блокировке,
          // не при смене сети или ручном переключении пользователем.
          if (event.reason != FailoverReason.networkChange &&
              event.reason != FailoverReason.manual) {
            unawaited(
              sl<NetworkProfileMemory>()
                  .recordFailure(protocol: event.fromProtocol),
            );
            unawaited(
              sl<NetworkProfileMemory>()
                  .recordSuccess(protocol: event.toProtocol),
            );
          }
          if (sl.isRegistered<NetworkChangeWatcher>()) {
            sl<NetworkChangeWatcher>().updateTunnelState(
              isConnected: true,
              currentProtocol: event.toProtocol,
              availableProtocols: service.availableProtocols,
            );
          }
        }),
      );

      final recovery = TunnelStartupRecovery(
        service: service,
        failover: failover,
        killSwitchEnabled: () =>
            sl<SettingsController>().effectiveKillSwitchEnabled,
        onFailureRecorded: (nodeId, nodeAddress, protocol) {
          if (sl.isRegistered<ServerListController>()) {
            unawaited(
              sl<ServerListController>().recordConnectionFailure(
                nodeId: nodeId,
                nodeAddress: nodeAddress,
                protocol: protocol,
              ),
            );
          }
        },
      );

      tunnelSubs.add(
        service.stateStream.listen((state) {
          if (state == ConnectionState.connected ||
              state == ConnectionState.disconnected ||
              state == ConnectionState.error) {
            CoreEventLog.instance.record(
              'tunnel',
              state == ConnectionState.error
                  ? CoreLogLevel.error
                  : CoreLogLevel.info,
              'state=${state.name}',
            );
          }
          if (state == ConnectionState.connected) {
            // Подсказка «правила заработают после переподключения» снята:
            // новая сессия собрана уже с ними. Настоящие ошибки не трогаем.
            if (sl.isRegistered<SplitTunnelController>()) {
              sl<SplitTunnelController>().clearNotice();
            }
          }
          final node = service.currentNode;
          if (state == ConnectionState.connected && node != null) {
            if (sl.isRegistered<NetworkChangeWatcher>()) {
              sl<NetworkChangeWatcher>().updateTunnelState(
                isConnected: true,
                currentProtocol: node.protocol,
                availableProtocols: service.availableProtocols,
              );
            }
            if (!failover.isFailoverInProgress) {
              unawaited(
                failover.start(
                  node,
                  node.protocol,
                  availableProtocols: service.availableProtocols,
                  availableCandidates: service.availableChannels,
                  canaryTcpPort: service.canaryTcpPort,
                ),
              );
            }
            if (sl.isRegistered<ServerListController>()) {
              unawaited(
                sl<ServerListController>().recordConnectionSuccess(
                  protocol: node.protocol,
                  relayId: service.currentRelayNode?.id,
                  nodeId: node.id,
                  nodeAddress: node.address,
                ),
              );
            }
            // Один раз предлагаем исключение из энергосбережения (Android).
            unawaited(
              sl<BackgroundProtectionService>().maybePromptAfterFirstConnect(),
            );
            // Bootstrap-through-Tunnel: если .srs или автообновление провалились без VPN,
            // тихо докачиваем их после подключения (с учётом backoff в updater).
            final splitTunnel = sl.isRegistered<SplitTunnelController>()
                ? sl<SplitTunnelController>()
                : null;
            for (final provider in ProviderRouting.allProviders()) {
              final needsMissing = splitTunnel != null &&
                  splitTunnel.shouldSyncProviderRuleSets(provider.storageKey);
              if (provider.hasPendingRuleSetRetries || needsMissing) {
                unawaited(provider.syncRuleSets());
              }
              if (provider.updater?.status ==
                  SubscriptionUpdateStatus.fallbackLkg) {
                unawaited(provider.checkAutoUpdateIfDue());
              }
            }
            if (sl.isRegistered<SplitTunnelController>()) {
              unawaited(sl<SplitTunnelController>().retryPendingGeoRuleSets());
            }
          } else if (state == ConnectionState.disconnected ||
              (state == ConnectionState.error && service.isKillSwitchActive)) {
            if (sl.isRegistered<NetworkChangeWatcher>()) {
              sl<NetworkChangeWatcher>().updateTunnelState(isConnected: false);
            }
            unawaited(failover.stop());
          }
        }),
      );
      // Списки в UI следуют за провайдером подключённого сервера.
      tunnelSubs.add(
        service.stateStream
            .listen((_) => ProviderRouting.uiSync?.call(service.currentNode)),
      );
      tunnelSubs.add(
        service.coreErrorStream.listen((error) {
          CoreEventLog.instance.recordCoreLine(error);
          if (error == DiagnosticsConstants.trafficVerificationFailedError) {
            unawaited(recovery.handleVerificationFailure());
            return;
          }
          failover.reportCoreError(error);
        }),
      );
      if (!sl.isRegistered<DesktopPowerChannel>()) {
        final power = DesktopPowerChannel();
        tunnelSubs.add(
          power.events.listen((event) {
            if (event == DesktopPowerEvent.suspend) {
              if (service.currentState == ConnectionState.connected) {
                failover.onNetworkLost();
              }
              unawaited(service.notifySystemSuspend());
            } else if (event == DesktopPowerEvent.resume) {
              unawaited(() async {
                await service.notifySystemResume();
                if (service.currentState == ConnectionState.connected) {
                  failover.onNetworkRestored();
                  if (sl.isRegistered<StrictIsolationCoordinator>() &&
                      sl<StrictIsolationCoordinator>().isEnabled) {
                    unawaited(sl<StrictIsolationCoordinator>().verifyExitIp());
                  }
                }
              }());
            }
          }),
        );
        sl.registerSingleton<DesktopPowerChannel>(
          power,
          dispose: (p) => p.dispose(),
        );
      }
      return service;
    },
    dispose: (service) {
      for (final sub in tunnelSubs) {
        unawaited(sub.cancel());
      }
      tunnelSubs.clear();
      if (settingsRefreshListener != null &&
          sl.isRegistered<SettingsController>()) {
        sl<SettingsController>().removeListener(settingsRefreshListener!);
      }
      if (prefRefreshListener != null &&
          sl.isRegistered<NodeProtocolPreferenceController>()) {
        sl<NodeProtocolPreferenceController>()
            .removeListener(prefRefreshListener!);
      }
      service.dispose();
    },
  );
  sl.registerLazySingleton<CaptivePortalCoordinator>(() {
    final coordinator = CaptivePortalCoordinator(
      probeService: sl<NetworkProbeService>(),
      vpnService: sl<VpnConnectionService>(),
      killSwitchEnabled: () =>
          sl<SettingsController>().effectiveKillSwitchEnabled,
      autoPauseEnabled: () => sl<SettingsController>().captiveAutoPauseEnabled,
      systemLockdownEnabled: () async =>
          sl.isRegistered<SystemLockdownController>() &&
          await sl<SystemLockdownController>().isLockdownEnabled(),
      openSystemVpnSettings: () =>
          sl<SystemLockdownController>().openSettings(),
      // При паузе для портала ослабляем только нативный Kill Switch, не трогая настройку на диске.
      setKillSwitchEnabled: (enabled) =>
          sl<VpnConnectionService>().suspendNativeKillSwitch(enabled),
      onPortalMonitorStateChanged: (active) {
        if (sl.isRegistered<NetworkChangeWatcher>()) {
          sl<NetworkChangeWatcher>().setCaptiveMonitorActive(active);
        }
      },
    );
    ProviderRouting.captiveBypassDomainsProvider =
        () => coordinator.bypassDomains;
    return coordinator;
  });
  // Объясняет сбой: «оператор пропускает только часть сайтов» не лечится
  // из приложения, и человеку нужно честно это сказать.
  sl.registerLazySingleton<NetworkRestrictionCoordinator>(
    () => NetworkRestrictionCoordinator(
      detector: NetworkRestrictionDetector(
        probe: sl<PhysicalConnectivityProbe>(),
      ),
      states: sl<VpnConnectionService>().stateStream,
      currentState: () => sl<VpnConnectionService>().currentState,
    ),
    dispose: (c) => c.dispose(),
  );
  StreamSubscription<Object?>? nodeChangeSub;
  sl.registerLazySingleton<ConnectionController>(
    () {
      final controller = ConnectionController(
        sl<VpnConnectionService>(),
        handleLockedDisconnect: () async =>
            sl.isRegistered<SystemLockdownController>() &&
            await sl<SystemLockdownController>().handleLockedDisconnect(),
      );
      nodeChangeSub = controller.nodeChanges.listen((node) {
        final service = sl<VpnConnectionService>();
        ProviderRouting.uiSync?.call(node);
        if (sl.isRegistered<FailoverOrchestrator>()) {
          final failover = sl<FailoverOrchestrator>();
          final sameSelection = failover.currentNode?.id == node.id &&
              failover.currentChannelKey == node.candidateKey;
          if (!failover.isFailoverInProgress && !sameSelection) {
            unawaited(
              failover.start(
                node,
                node.protocol,
                availableProtocols: service.availableProtocols,
                availableCandidates: service.availableChannels,
                canaryTcpPort: service.canaryTcpPort,
              ),
            );
          }
        }
        if (sl.isRegistered<NetworkChangeWatcher>()) {
          sl<NetworkChangeWatcher>().updateTunnelState(
            isConnected: true,
            currentProtocol: node.protocol,
            availableProtocols: service.availableProtocols,
          );
        }
        if (sl.isRegistered<ServerListController>()) {
          unawaited(
            sl<ServerListController>().recordConnectionSuccess(
              protocol: node.protocol,
              relayId: service.currentRelayNode?.id,
              nodeId: node.id,
              nodeAddress: node.address,
            ),
          );
        }
      });
      return controller;
    },
    dispose: (controller) {
      unawaited(nodeChangeSub?.cancel());
      nodeChangeSub = null;
      controller.dispose();
    },
  );
  // Кнопка «Починить»: проверка ограничения → другой канал → другой DNS.
  // Шаг «следующая дверь» подключится в волне C, пока его нет.
  sl.registerLazySingleton<ConnectionFixCoordinator>(
    () {
      final actions = ConnectionFixActions(
        connection: sl<ConnectionController>(),
        service: sl<VpnConnectionService>(),
        settings: sl<SettingsController>(),
        assessRestriction: () => sl<NetworkRestrictionCoordinator>().assess(),
      );
      return ConnectionFixCoordinator(
        fixer: ConnectionFixer(
          assessRestriction: actions.checkRestriction,
          switchToNextProtocol: actions.switchToNextProtocol,
          switchToAlternativeDns: actions.switchToAlternativeDns,
        ),
      );
    },
    dispose: (c) => c.dispose(),
  );
}

KeyValueStorage _resolveSessionStorage() {
  final legacy = sl<KeyValueStorage>();
  if (!sl.isRegistered<SerializedSecureStorage>()) return legacy;
  return SecureSubscriptionStorage(
    secure: sl<SerializedSecureStorage>(),
    legacy: legacy,
    compactLegacy: legacy is HiveStorage ? legacy.compact : null,
  );
}
