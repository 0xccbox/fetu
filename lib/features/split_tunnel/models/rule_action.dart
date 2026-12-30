/// Действие правила раздельного туннелирования.
///
/// Определяет, через какой outbound конфигурации sing-box
/// пойдёт трафик, совпавший с правилом.
library;

/// Действие над совпавшим трафиком: через VPN / напрямую / блокировка /
/// через отдельный закреплённый сервер.
enum RuleAction {
  /// Трафик идёт через VPN-прокси.
  proxy('proxy'),

  /// Трафик идёт напрямую, минуя VPN.
  direct('direct'),

  /// Трафик блокируется (kill switch на уровне правила).
  block('block'),

  /// Трафик идёт через отдельный закреплённый сервер (`SplitRule.exitServerId`).
  ///
  /// Используется только приложениями и программами компьютера. Если
  /// закреплённый сервер недоступен, правило закрывает трафик (`reject`),
  /// а не уводит его в основной VPN или напрямую.
  server('server');

  const RuleAction(this.outboundTag);

  /// Тег outbound в конфигурации sing-box.
  final String outboundTag;

  /// Правило выбирает отдельный закреплённый сервер, а не общий выход.
  bool get isPinnedExit => this == RuleAction.server;

  /// Разбирает действие из JSON-значения хранилища.
  ///
  /// Неизвестное или повреждённое значение трактуется как
  /// [RuleAction.proxy] (безопасный вариант по умолчанию),
  /// чтобы битое хранилище не ломало приложение при старте.
  static RuleAction fromName(String? name) => switch (name) {
        'proxy' => RuleAction.proxy,
        'direct' => RuleAction.direct,
        'block' => RuleAction.block,
        'server' => RuleAction.server,
        _ => RuleAction.proxy,
      };
}
