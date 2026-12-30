/// Закреплённый выходной узел для правил «Через сервер…».
///
/// Один VPN-туннель Fetu может держать несколько выходов одновременно:
/// основной (`proxy`) и дополнительные (`srv_<id>`). Сюда попадает только
/// узел, реально найденный в подписке пользователя; сам поиск выполняет
/// DI-слой, а генератор получает готовый список.
library;

import 'package:meta/meta.dart';

import 'server_node.dart';

/// Детерминированные теги закреплённых выходов в конфигурации `sing-box`.
abstract final class ExitOutboundTags {
  /// Префикс тега выходного узла.
  static const String prefix = 'srv_';

  /// Префикс DNS-сервера, привязанного к закреплённому выходу.
  static const String dnsPrefix = 'dns_';

  /// Безопасный детерминированный тег outbound для [serverId].
  ///
  /// Идентификатор узла приходит из подписки и может содержать любые
  /// символы. Для тега оставляем `[A-Za-z0-9_.-]`, обрезаем до 32 символов и
  /// добавляем FNV-1a хэш исходного id: разные id не склеиваются в один тег.
  static String forServerId(String serverId) {
    final raw = serverId.trim();
    final safe = raw.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    final short = safe.length > 32 ? safe.substring(0, 32) : safe;
    return '$prefix${short}_${_fnv1a(raw)}';
  }

  /// Тег DNS-сервера, идущего через тот же выход.
  static String dnsForServerId(String serverId) =>
      '$dnsPrefix${forServerId(serverId)}';

  static String _fnv1a(String value) {
    var hash = 0xcbf29ce484222325;
    for (final code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash
        .toUnsigned(64)
        .toRadixString(16)
        .padLeft(16, '0')
        .substring(0, 8);
  }
}

/// Дополнительный выход, доступный в текущем конфиге.
@immutable
class PinnedExit {
  /// Создаёт закреплённый выход для узла подписки.
  const PinnedExit({required this.serverId, required this.node});

  /// Идентификатор узла из подписки (совпадает с `SplitRule.exitServerId`).
  final String serverId;

  /// Разрежённый узел с адресом, протоколом и конфигом подключения.
  final ServerNode node;

  /// Тег outbound этого выхода.
  String get tag => ExitOutboundTags.forServerId(serverId);

  /// Тег DNS-сервера этого выхода.
  String get dnsTag => ExitOutboundTags.dnsForServerId(serverId);

  /// Можно ли поднимать этот выход отдельным outbound в текущем ядре.
  ///
  /// Модульные транспорты (OlcRTC/StormDNS) используют общий loopback-эндпоинт
  /// по `moduleId` и на первом этапе не масштабируются на несколько выходов.
  bool get isSupported =>
      !node.isModuleTransport && node.protocol.coreSupported;

  /// Оставляет только поддерживаемые выходы без дублей по [serverId].
  static List<PinnedExit> supported(Iterable<PinnedExit> exits) {
    final seen = <String>{};
    return [
      for (final exit in exits)
        if (exit.isSupported && seen.add(exit.serverId)) exit,
    ];
  }

  /// Карта «id узла → тег outbound» для правил и DNS.
  ///
  /// Основной узел [mainNodeId] тоже входит в карту с тегом `proxy`, чтобы
  /// правило «через сервер», выбравшее тот же сервер, шло через основной
  /// выход, а не закрывалось как отсутствующее.
  static Map<String, String> tags({
    required String? mainNodeId,
    required Iterable<PinnedExit> exits,
  }) {
    final main = mainNodeId?.trim() ?? '';
    return {
      if (main.isNotEmpty) main: 'proxy',
      for (final exit in exits)
        if (exit.isSupported && exit.serverId != main) exit.serverId: exit.tag,
    };
  }

  /// Копия с другим узлом (например, после применения сетевой подсказки).
  PinnedExit copyWith({ServerNode? node}) =>
      PinnedExit(serverId: serverId, node: node ?? this.node);
}
