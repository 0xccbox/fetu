/// Разрешение закреплённых выходов из текущих подписок пользователя.
///
/// Правило хранит только `SplitRule.exitServerId`; здесь по нему находится
/// актуальный узел подписки и превращается в [PinnedExit] с адресом/ключами.
/// Каскадные и модульные узлы, а также исчезнувшие id выходом не становятся:
/// их приложения закрываются (`reject`), а не уходят в обход.
library;

import 'package:fetu/features/connection/models/pinned_exit.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/split_tunnel/models/exit_server_option.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';
import 'package:fetu/features/subscription/controllers/subscription_controller.dart';
import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:get_it/get_it.dart';

/// Находит узлы-выходы и готовит их для конфига и интерфейса.
class PinnedExitResolver {
  /// Создаёт резолвер поверх [providers] (список текущих провайдеров).
  const PinnedExitResolver({
    required List<SubscriptionController> Function() providers,
  }) : _providers = providers;

  final List<SubscriptionController> Function() _providers;

  /// Резолвер из зарегистрированного [ProvidersController] (или пустой).
  static PinnedExitResolver fromGetIt(GetIt sl) {
    return PinnedExitResolver(
      providers: () => sl.isRegistered<ProvidersController>()
          ? sl<ProvidersController>().all
          : const <SubscriptionController>[],
    );
  }

  /// Является ли узел [node] релеем или выходом каскада (не годится как выход).
  bool _isCascadeNode(SubscriptionController provider, SubscriptionNode node) {
    final cascade = provider.subscription?.cascade;
    if (cascade == null || !cascade.enabled) return false;
    if (cascade.relays.isNotEmpty &&
        cascade.resolveRelaysForExitNode(node.id).isNotEmpty) {
      return true;
    }
    return false;
  }

  /// Строка-причина, почему узел [node] нельзя выбрать закреплённым выходом.
  String? _unavailableReasonFor(
    SubscriptionController provider,
    SubscriptionNode node,
  ) {
    if (_isCascadeNode(provider, node)) return 'cascade';
    if (node.protocols.isEmpty) return 'no_protocol';
    final candidates = node.toProtocolCandidates();
    if (candidates.isEmpty) return 'no_supported_protocol';
    // Модульные транспорты и неподдерживаемые протоколы не годятся как выход.
    final usable = candidates.where((c) {
      final p = c.protocol;
      return !p.isModuleTransport && p.coreSupported;
    });
    if (usable.isEmpty) return 'unsupported_protocol';
    return null;
  }

  /// Разрешает id из правил в фактические выходы.
  ///
  /// Возвращает только те id, которые реально найдены и пригодны; остальные
  /// остаются закрытыми (`reject`) до восстановления узла.
  List<PinnedExit> resolveExits(Iterable<String> serverIds) {
    final wanted = <String>{
      for (final id in serverIds)
        if (id.trim().isNotEmpty) id.trim(),
    };
    if (wanted.isEmpty) return const <PinnedExit>[];
    final result = <PinnedExit>[];
    final resolved = <String>{};
    for (final provider in _providers()) {
      final subscription = provider.subscription;
      if (subscription == null || provider.isExpired) continue;
      for (final node in subscription.nodes) {
        if (!wanted.contains(node.id) || !resolved.add(node.id)) continue;
        if (_unavailableReasonFor(provider, node) != null) continue;
        try {
          final server = _preferredNode(node);
          if (server == null) continue;
          result.add(PinnedExit(serverId: node.id, node: server));
        } on Object {
          // Узел без пригодного протокола/адреса просто не становится выходом.
        }
      }
    }
    return List.unmodifiable(result);
  }

  /// Предпочтительный [ServerNode] узла для закреплённого выхода.
  ///
  /// Берём первый по приоритету канал, пригодный для отдельного outbound:
  /// у смешанного узла (OlcRTC + обычный протокол) модульный канал не должен
  /// закрывать весь узел. Для чисто-обычных узлов это тот же лучший протокол,
  /// что выбирает обычное подключение.
  ServerNode? _preferredNode(SubscriptionNode node) {
    final candidates = node.toProtocolCandidates();
    for (final candidate in candidates) {
      if (!candidate.isModuleTransport && candidate.protocol.coreSupported) {
        return candidate;
      }
    }
    return null;
  }

  /// Реально доступные id закреплённых выходов для правил [rules].
  Set<String> availableIds(Iterable<SplitRule> rules) => resolveExits(
        pinnedIdsFromRules(rules),
      ).map((exit) => exit.serverId).toSet();

  /// id серверов, закреплённых включёнными правилами приложений/программ.
  static Iterable<String> pinnedIdsFromRules(Iterable<SplitRule> rules) sync* {
    for (final rule in rules) {
      if (!rule.enabled || rule.action != RuleAction.server) continue;
      if (rule.type != RuleType.app && rule.type != RuleType.process) continue;
      final id = rule.exitServerId?.trim() ?? '';
      if (id.isNotEmpty) yield id;
    }
  }

  /// Варианты для меню «Через сервер…»: все узлы подписок с причинами недоступности.
  List<ExitServerOption> optionsForUi() {
    final options = <ExitServerOption>[];
    final taken = <String>{};
    for (final provider in _providers()) {
      final subscription = provider.subscription;
      if (subscription == null || provider.isExpired) continue;
      for (final node in subscription.nodes) {
        if (!taken.add(node.id)) continue;
        final reason = _unavailableReasonFor(provider, node);
        options.add(
          ExitServerOption(
            id: node.id,
            name: node.name.isEmpty ? node.id : node.name,
            countryCode: node.country ?? '??',
            unavailableReason: reason,
          ),
        );
      }
    }
    return List.unmodifiable(options);
  }
}
