/// Модель диагностического отчёта (immutable, AGENTS.md правило 10).
///
/// Содержит обезличенный снимок состояния приложения для техподдержки:
/// версию, платформу, состояние туннеля, протокол, метрики, задержку,
/// режим и правила маршрутизации, тип сети и данные подписки.
///
/// Правило 16: отчёт НЕ содержит адресов серверов, внутренних узлов
/// бэкенда, URL и credentials.
library;

import 'package:flutter/foundation.dart';

import '../../connection/models/connection_error.dart';
import '../../connection/models/connection_metrics.dart';
import '../../connection/models/connection_state.dart';
import '../../connection/models/server_node.dart';
import '../../connection/models/tunnel_core.dart';
import '../../connection/models/tunnel_core_choice.dart';
import '../../connection/models/tunnel_core_journal_summary.dart';
import '../../servers/models/network_kind.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../split_tunnel/models/routing_mode.dart';

/// Снимок состояния для отчёта (собирается в DI-корне).
@immutable
class DiagnosticSnapshot {
  /// Создаёт снимок.
  const DiagnosticSnapshot({
    required this.uiMode,
    required this.tunnelMode,
    required this.connectionState,
    required this.activeSplitRules,
    required this.totalSplitRules,
    this.platformLabel,
    this.protocol,
    this.connectionError,
    this.metrics,
    this.routingMode,
    this.networkKind,
    this.hasCaptivePortal = false,
    this.providerName,
    this.subscriptionExpiresAt,
    this.subscriptionNodeCount,
    this.startupWarnings = const <String>[],
    this.tunnelCore,
    this.tunnelCoreReason,
    this.coreJournal,
  });

  /// Текущий режим интерфейса.
  final UiExperienceMode uiMode;

  /// Режим VPN-ядра: 'real' (настоящий туннель) или 'mock' (разработка).
  final String tunnelMode;

  /// Ядро активной сессии, а без сессии — ядро для следующего подключения.
  ///
  /// null — режим mock или ядро неизвестно.
  final TunnelCore? tunnelCore;

  /// Почему сессия досталась этому ядру.
  ///
  /// null — сессии нет (показано ядро для следующего подключения) или причина
  /// неизвестна.
  final TunnelCoreChoiceReason? tunnelCoreReason;

  /// Локальные счётчики «какое ядро везло подключения и почему».
  ///
  /// null — журнал недоступен; пустой — подключений ещё не было.
  final TunnelCoreJournalSummary? coreJournal;

  /// Состояние подключения.
  final ConnectionState connectionState;

  /// Читаемое название платформы/ОС (Windows, Android, iOS и т.д.).
  final String? platformLabel;

  /// Протокол текущего узла (null — узел не выбран).
  final ProtocolType? protocol;

  /// Код последней ошибки подключения (если есть).
  final ConnectionError? connectionError;

  /// Метрики подключения (null — туннель не активен).
  final ConnectionMetrics? metrics;

  /// Режим маршрутизации (Global / Smart / Selective).
  final RoutingMode? routingMode;

  /// Число активных правил маршрутизации.
  final int activeSplitRules;

  /// Общее число правил маршрутизации.
  final int totalSplitRules;

  /// Тип активной сети (Wi-Fi, мобильная, проводная).
  final NetworkKind? networkKind;

  /// Обнаружен ли captive-портал (страница авторизации в сети).
  final bool hasCaptivePortal;

  /// Название провайдера подписки (null — подписки нет).
  final String? providerName;

  /// Срок действия подписки.
  final DateTime? subscriptionExpiresAt;

  /// Число серверов подписки.
  final int? subscriptionNodeCount;

  /// Обезличенные ошибки инициализации контроллеров при запуске.
  final List<String> startupWarnings;
}

/// Готовый диагностический отчёт.
@immutable
class DiagnosticReport {
  /// Создаёт отчёт.
  const DiagnosticReport({
    required this.snapshot,
    required this.generatedAt,
    required this.appVersion,
    this.realDelayMs,
  });

  /// Снимок состояния.
  final DiagnosticSnapshot snapshot;

  /// Момент генерации отчёта.
  final DateTime generatedAt;

  /// Версия приложения.
  final String appVersion;

  /// Последний результат зонда Real-Delay (null — не измерялся).
  final int? realDelayMs;

  /// Есть ли метрики активного туннеля.
  bool get hasMetrics => snapshot.metrics != null;
}
