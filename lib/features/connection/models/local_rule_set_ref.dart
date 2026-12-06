/// Описание локального бинарного `.srs` rule-set'а для sing-box.
library;

import 'package:meta/meta.dart';

import '../../split_tunnel/models/rule_action.dart';

/// Иммутабельная ссылка на кэшированный `.srs`-файл на устройстве.
@immutable
class LocalRuleSetRef {
  /// Создаёт ссылку на локальный `.srs`-файл.
  const LocalRuleSetRef({
    required this.tag,
    required this.path,
    this.action = RuleAction.direct,
    this.isIpOnly = false,
  });

  /// Уникальный тег набора в `route.rule_set`.
  final String tag;

  /// Абсолютный путь к `.srs`-файл на диске.
  final String path;

  /// Действие маршрутизации для совпавших адресов/доменов.
  final RuleAction action;

  /// Содержит ли `.srs`-набор исключительно IP/CIDR-правила (нельзя передавать в `dns.rules` при `evaluate`).
  final bool isIpOnly;

  @override
  bool operator ==(Object other) =>
      other is LocalRuleSetRef &&
      other.tag == tag &&
      other.path == path &&
      other.action == action &&
      other.isIpOnly == isIpOnly;

  @override
  int get hashCode => Object.hash(tag, path, action, isIpOnly);
}
