/// Решение: какие российские приложения полностью исключить из VPN-туннеля.
///
/// Исключение делается на уровне Android (`VpnService.Builder.addDisallowedApplication`
/// через `exclude_package` в TUN sing-box): приложение не видит VPN-сеть и его
/// пробы внешнего IP и «заблокированных» хостов идут напрямую, как без VPN.
///
/// Включается тем же тумблером, что и региональный прямой набор RU
/// (`SplitTunnelController.bypassRussianApps`), чтобы в UI не было двух
/// дублирующих настроек. Не применяется в режиме «Всё через VPN» и при
/// строгой изоляции (там действует политика «весь трафик только через VPN»),
/// а также на не-Android платформах.
library;

import '../models/routing_mode.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../models/split_rule.dart';
import 'russian_app_packages.dart';

/// Чистый резолвер списка пакетов для исключения из TUN.
abstract final class RussianAppsBypass {
  /// Возвращает пакеты, которые нужно исключить из VPN, или пустой список.
  ///
  /// Явные правила пользователя для приложения (`Через VPN`/`Блок`)
  /// уважаются: такой пакет остаётся внутри туннеля.
  static List<String> resolve({
    required bool enabled,
    required RoutingMode mode,
    required bool isAndroid,
    required List<SplitRule> rules,
  }) {
    if (!enabled || !isAndroid || mode == RoutingMode.global) {
      return const <String>[];
    }
    final stayInVpn = <String>{};
    for (final rule in rules) {
      if (!rule.enabled || rule.type != RuleType.app) continue;
      if (rule.action == RuleAction.direct) continue;
      stayInVpn.addAll(SplitRule.splitPattern(rule.pattern));
    }
    return List<String>.unmodifiable([
      for (final pkg in russianAppPackages)
        if (!stayInVpn.contains(pkg)) pkg,
    ]);
  }
}
