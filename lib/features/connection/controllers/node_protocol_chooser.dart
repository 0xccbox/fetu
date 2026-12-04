/// Выбор канала (протокола) узла с живым переключением активного туннеля.
///
/// Выделено из `HomeScreen` (AGENTS.md №1, №11): экран определяет, активен ли
/// узел, а решение «закрепить / пересчитать «Авто» / переключить на лету»
/// принимается здесь.
library;

import '../../subscription/models/subscription_node.dart';
import '../models/server_node.dart' show ProtocolType;
import 'connection_controller.dart';
import 'node_protocol_preference_controller.dart';

/// Применяет выбор канала пользователя.
class NodeProtocolChooser {
  /// Создаёт обработчик выбора канала.
  const NodeProtocolChooser({
    required this.connection,
    required this.preferences,
  });

  /// Контроллер подключения (live-переключение).
  final ConnectionController connection;

  /// Хранилище закреплённых каналов узлов.
  final NodeProtocolPreferenceController preferences;

  /// Применяет выбор [protocol] для [node]; `null` — «Авто».
  ///
  /// Неактивный узел: выбор только сохраняется. Активный: переключение на
  /// лету. Для «Авто» канал пересчитывается через [autoProtocol] (подбор под
  /// текущую сеть) и порядок провайдера, а список резервных каналов
  /// собирается из самого узла, а не из устаревшего состояния подключения.
  /// [originIndex] — индекс узла-источника запуска в списке (-1, если он
  /// неизвестен), [nodeIndex] — индекс выбранного узла. [isStale] — экран
  /// закрыт или уже идёт другое переключение.
  Future<void> choose({
    required SubscriptionNode node,
    required ProtocolType? protocol,
    required int originIndex,
    required int nodeIndex,
    required Future<ProtocolType?> Function() autoProtocol,
    required bool Function() isStale,
  }) async {
    if (!_isActive(node, originIndex, nodeIndex)) {
      await preferences.setPreference(node.id, protocol);
      return;
    }
    final preferred = protocol ?? await autoProtocol();
    if (isStale()) return;
    final order = node.toProtocolCandidates(preferred: preferred);
    final target = protocol ?? (order.isEmpty ? null : order.first.protocol);
    final switched = await connection.switchProtocol(
      target,
      candidates: order,
    );
    if (switched) await preferences.setPreference(node.id, protocol);
  }

  /// Активен ли [node]: совпал источник запуска, а если он неизвестен —
  /// узнаём узел по id и адресу, чтобы выбор не «терялся».
  bool _isActive(SubscriptionNode node, int originIndex, int nodeIndex) {
    if (!connection.state.isActive) return false;
    if (originIndex >= 0) return originIndex == nodeIndex;
    final running = connection.currentNode;
    return running != null &&
        running.id == node.id &&
        running.address == node.primaryAddress;
  }
}
