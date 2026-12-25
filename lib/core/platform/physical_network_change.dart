/// Обезличенное событие физической сети от нативного Android-моста (`NOT_VPN`).
library;

/// Что произошло с физическим сетевым путём (не с VPN-интерфейсом).
enum PhysicalNetworkAction {
  /// Первичный снимок сети при старте монитора (для дедупликации, без хэндовера).
  initial,

  /// Появилась или сменилась физическая сеть при уже активной связи.
  changed,

  /// Все физические сети с интернетом пропали (авиарежим, отсутствие покрытия).
  lost,

  /// Физическая сеть вернулась после полной потери.
  restored,

  /// Включён или выключен сам нативный монитор физических сетей (`NOT_VPN`).
  monitorState,
}

/// Снимок физического сетевого пути без адресов и SSID.
class PhysicalNetworkChange {
  /// Создаёт событие физической сети.
  const PhysicalNetworkChange({
    required this.action,
    required this.kind,
    required this.networkKey,
    this.monitorActive,
  });

  /// Служебное событие изменения активности физического монитора (не смена сети).
  bool get isMonitorState => action == PhysicalNetworkAction.monitorState;

  /// Действие (смена / потеря / восстановление).
  final PhysicalNetworkAction action;

  /// Вид физической сети (`wifi`, `cellular`, `ethernet`, `other` или `none`).
  final String kind;

  /// Обезличенный ключ текущей физической сети для дедупликации.
  final String networkKey;

  /// Активен ли нативный монитор `NOT_VPN` (заполнено для `monitorState`).
  final bool? monitorActive;

  /// Разбор payload канала `onPhysicalNetworkChanged` / `getPhysicalNetworkSnapshot`.
  static PhysicalNetworkChange? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final actionRaw = raw['action'];
    final action = switch (actionRaw) {
      'initial' => PhysicalNetworkAction.initial,
      'changed' => PhysicalNetworkAction.changed,
      'lost' => PhysicalNetworkAction.lost,
      'restored' => PhysicalNetworkAction.restored,
      'monitorState' => PhysicalNetworkAction.monitorState,
      _ => null,
    };
    if (action == null) return null;
    if (action == PhysicalNetworkAction.monitorState) {
      final active = raw['monitorActive'] == true;
      return PhysicalNetworkChange(
        action: PhysicalNetworkAction.monitorState,
        kind: 'none',
        networkKey: '',
        monitorActive: active,
      );
    }
    final snapshot = raw['snapshot'];
    final map = snapshot is Map ? snapshot : raw;
    final kind = (map['kind'] as String?)?.trim();
    final key = (map['networkKey'] as String?)?.trim() ?? '';
    if (action == PhysicalNetworkAction.lost) {
      return const PhysicalNetworkChange(
        action: PhysicalNetworkAction.lost,
        kind: 'none',
        networkKey: '',
      );
    }
    if (kind == null || kind.isEmpty || kind == 'none' || key.isEmpty) {
      return null;
    }
    return PhysicalNetworkChange(action: action, kind: kind, networkKey: key);
  }
}
