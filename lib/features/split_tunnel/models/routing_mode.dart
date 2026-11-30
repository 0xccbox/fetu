/// Режим маршрутизации раздельного туннелирования.
///
/// Определяет поведение для трафика, не совпавшего ни с одним
/// пользовательским правилом или пакетом (`route.final` в sing-box).
library;

import 'rule_action.dart';

/// Верхнеуровневый режим маршрутизации трафика (1-тап выбор в UI).
enum RoutingMode {
  /// Весь трафик через VPN (максимальная приватность).
  global('global', RuleAction.proxy),

  /// Умный режим: местные ресурсы и домашняя сеть напрямую, остальное — через VPN.
  smart('smart', RuleAction.proxy),

  /// Только выбранные сайты/пакеты через VPN, остальное — напрямую.
  selective('selective', RuleAction.direct);

  const RoutingMode(this.wireName, this.defaultAction);

  /// Сериализуемое имя режима (JSON / подписка / хранилище).
  final String wireName;

  /// Действие по умолчанию (`route.final`) для неопознанного трафика.
  final RuleAction defaultAction;

  /// Тег итогового outbound в sing-box (`proxy` или `direct`).
  String get finalOutboundTag => defaultAction.outboundTag;

  /// Разбирает режим из строки (безопасный fallback — [RoutingMode.smart]).
  static RoutingMode fromName(String? raw) =>
      switch (raw?.trim().toLowerCase()) {
        'global' || 'all' || 'full' || 'proxy' => RoutingMode.global,
        'selective' || 'only_selected' || 'direct' => RoutingMode.selective,
        'smart' || 'auto' => RoutingMode.smart,
        _ => RoutingMode.smart,
      };
}
