/// Иммутабельное представление профиля маршрутизации одного VPN-провайдера.
///
/// Используется в `SplitTunnelController` и UI, чтобы фича `split_tunnel`
/// оставалась изолированной от `subscription` (проверка `architecture_check`).
library;

import 'package:meta/meta.dart';

import 'routing_pack.dart';

/// Профиль правил одного добавленного провайдера (подписки).
@immutable
class ProviderRoutingProfile {
  /// Создаёт профиль маршрутизации провайдера.
  const ProviderRoutingProfile({
    required this.id,
    required this.name,
    this.packs = const <RoutingPack>[],
    this.statuses = const <String, PackSyncStatus>{},
    this.isPrimary = false,
    this.isConnectedOwner = false,
    this.isActiveForRouting = false,
  });

  /// Идентификатор хранилища подписки (`SubscriptionController.storageKey`).
  final String id;

  /// Отображаемое название сервиса/подписки.
  final String name;

  /// Все пакеты маршрутизации этого провайдера (`.srs` и инлайн).
  final List<RoutingPack> packs;

  /// Статусы синхронизации `.srs`-файлов этого провайдера.
  final Map<String, PackSyncStatus> statuses;

  /// Основная ли это подписка.
  final bool isPrimary;

  /// Принадлежит ли текущий/выбранный VPN-сервер этому провайдеру.
  final bool isConnectedOwner;

  /// Применяются ли сейчас правила именно этого провайдера.
  final bool isActiveForRouting;

  /// Передаёт ли провайдер хоть какие-то правила маршрутизации.
  bool get hasRules => packs.isNotEmpty;

  /// Есть ли среди правил провайдера удалённые `.srs`-геофайлы.
  bool get hasRemoteRuleSets => packs.any((p) => p.hasRemoteRuleSet);
}
