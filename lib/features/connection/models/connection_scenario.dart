/// Сценарий защиты: сохранённый набор маршрута, полной защиты и сервера.
///
/// Встроенные пресеты всегда доступны и не хранятся в памяти устройства.
/// Пользовательские сценарии сохраняют текущие настройки и один сервер (или
/// умный выбор), чтобы включать привычную конфигурацию одним тапом.
library;

import 'package:meta/meta.dart';

import '../../split_tunnel/models/routing_mode.dart';

/// Вид сценария: три готовых пресета и пользовательские.
enum ScenarioPreset {
  /// Повседневный режим: умный маршрут без строгой изоляции.
  home,

  /// Максимальная приватность: весь трафик в VPN и полная защита.
  maximum,

  /// Только выбранные сайты и приложения идут через VPN.
  selective,

  /// Пользовательский сценарий, снятый с текущих настроек.
  custom,
}

/// Иммутабельный сценарий защиты.
@immutable
class ConnectionScenario {
  /// Создаёт сценарий.
  const ConnectionScenario({
    required this.id,
    required this.preset,
    required this.routingMode,
    required this.strictIsolation,
    required this.smartSelection,
    this.customName,
    this.providerKey,
    this.nodeId,
    this.nodeLabel,
    this.channelKey,
  });

  /// Максимальная длина названия пользовательского сценария.
  static const int maxNameLength = 32;

  /// Сколько своих сценариев можно сохранить.
  static const int maxCustomCount = 6;

  /// Встроенный сценарий «Дом».
  static const ConnectionScenario home = ConnectionScenario(
    id: 'preset:home',
    preset: ScenarioPreset.home,
    routingMode: RoutingMode.smart,
    strictIsolation: false,
    smartSelection: true,
  );

  /// Встроенный сценарий «Максимальная защита».
  static const ConnectionScenario maximum = ConnectionScenario(
    id: 'preset:maximum',
    preset: ScenarioPreset.maximum,
    routingMode: RoutingMode.global,
    strictIsolation: true,
    smartSelection: true,
  );

  /// Встроенный сценарий «Только нужное».
  static const ConnectionScenario selective = ConnectionScenario(
    id: 'preset:selective',
    preset: ScenarioPreset.selective,
    routingMode: RoutingMode.selective,
    strictIsolation: false,
    smartSelection: true,
  );

  /// Готовые сценарии в порядке показа.
  static const List<ConnectionScenario> builtIns = <ConnectionScenario>[
    home,
    maximum,
    selective,
  ];

  /// Стабильный идентификатор сценария.
  final String id;

  /// Вид сценария.
  final ScenarioPreset preset;

  /// Название пользовательского сценария; null для встроенных.
  final String? customName;

  /// Режим маршрутизации, который включает сценарий.
  final RoutingMode routingMode;

  /// Включает ли сценарий полную защиту (строгую изоляцию).
  final bool strictIsolation;

  /// Подключать ли сервер через умный выбор.
  final bool smartSelection;

  /// Ключ хранилища провайдера, к которому относился сервер.
  final String? providerKey;

  /// Идентификатор сохранённого сервера; null для умного выбора.
  final String? nodeId;

  /// Название сохранённого сервера для подписи на карточке.
  final String? nodeLabel;

  /// Ключ канала сохранённого сервера; null означает «Авто».
  final String? channelKey;

  /// Пользовательский ли это сценарий.
  bool get isCustom => preset == ScenarioPreset.custom;

  /// Закреплён ли в сценарии конкретный сервер.
  bool get hasPinnedNode {
    final id = nodeId?.trim();
    return !smartSelection && id != null && id.isNotEmpty;
  }

  /// Восстанавливает сценарий из JSON или возвращает null для повреждённых данных.
  static ConnectionScenario? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _nonEmpty(raw['id']);
    final presetName = _nonEmpty(raw['preset']);
    if (id == null || presetName == null) return null;

    ScenarioPreset? preset;
    for (final value in ScenarioPreset.values) {
      if (value.name == presetName) {
        preset = value;
        break;
      }
    }
    if (preset == null) return null;

    final routingRaw = _nonEmpty(raw['routingMode']);
    RoutingMode? routingMode;
    for (final value in RoutingMode.values) {
      if (value.wireName == routingRaw) {
        routingMode = value;
        break;
      }
    }
    if (routingMode == null) return null;

    final customName = _nonEmpty(raw['name']);
    if (preset == ScenarioPreset.custom &&
        (customName == null || customName.length > maxNameLength)) {
      return null;
    }
    final nodeLabel = _nonEmpty(raw['nodeLabel']);

    return ConnectionScenario(
      id: id,
      preset: preset,
      customName: customName,
      routingMode: routingMode,
      strictIsolation: raw['strictIsolation'] == true,
      smartSelection: raw['smartSelection'] == true,
      providerKey: _nonEmpty(raw['providerKey']),
      nodeId: _nonEmpty(raw['nodeId']),
      nodeLabel: nodeLabel,
      channelKey: _nonEmpty(raw['channelKey']),
    );
  }

  /// Сериализует сценарий для локального хранилища.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'preset': preset.name,
        if (customName != null) 'name': customName,
        'routingMode': routingMode.wireName,
        'strictIsolation': strictIsolation,
        'smartSelection': smartSelection,
        if (providerKey != null) 'providerKey': providerKey,
        if (nodeId != null) 'nodeId': nodeId,
        if (nodeLabel != null) 'nodeLabel': nodeLabel,
        if (channelKey != null) 'channelKey': channelKey,
      };

  static String? _nonEmpty(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  bool operator ==(Object other) =>
      other is ConnectionScenario &&
      other.id == id &&
      other.preset == preset &&
      other.customName == customName &&
      other.routingMode == routingMode &&
      other.strictIsolation == strictIsolation &&
      other.smartSelection == smartSelection &&
      other.providerKey == providerKey &&
      other.nodeId == nodeId &&
      other.nodeLabel == nodeLabel &&
      other.channelKey == channelKey;

  @override
  int get hashCode => Object.hash(
        id,
        preset,
        customName,
        routingMode,
        strictIsolation,
        smartSelection,
        providerKey,
        nodeId,
        nodeLabel,
        channelKey,
      );
}
