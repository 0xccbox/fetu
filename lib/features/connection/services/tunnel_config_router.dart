/// Маршрутизатор конфигураций: по [TunnelCore] выбирает генератор строки конфига.
///
/// Все места, где собирается конфиг туннеля (композер, живое переключение,
/// выбор релея, список каналов), идут через этот класс — единственная точка,
/// где выбор ядра влияет на генерацию. Нативный слой получает готовую строку и
/// имя ядра, сам канал и Zero-Drop-механика не меняются.
library;

import '../../split_tunnel/models/routing_snapshot.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../models/config_generation_exception.dart';
import '../models/local_rule_set_ref.dart';
import '../models/server_node.dart';
import '../models/tun_app_filters.dart';
import '../models/tunnel_core.dart';
import '../models/tunnel_core_choice.dart';
import 'shoes/shoes_config_generator.dart';
import 'shoes/shoes_routing_builder.dart';
import 'singbox_config_generator.dart';
import 'tunnel_core_selector.dart';

abstract final class TunnelConfigRouter {
  /// Собирает конфиг для [node] на ядре [core] (по умолчанию — выбранное флагом).
  ///
  /// [relayNode] — входной узел каскада (трафик к [node] идёт через него).
  /// Бросает [ConfigGenerationException], если ядро не умеет такой узел.
  static String generate(
    ServerNode node, {
    TunnelCore? core,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    final effective = core ?? TunnelCoreSelector.current;
    return switch (effective) {
      TunnelCore.singBox => SingBoxConfigGenerator.generate(
          node,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          relayNode: relayNode,
          tunMtu: tunMtu,
        ),
      TunnelCore.shoes when TunnelCore.isShoesDesktopPlatform =>
        ShoesConfigGenerator.generateDesktop(
          node,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          relayNode: relayNode,
        ),
      TunnelCore.shoes => ShoesConfigGenerator.generate(
          node,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          relayNode: relayNode,
          tunMtu: tunMtu,
        ),
    };
  }

  /// Конфиг и ядро, которое его собрало.
  static ({String configJson, TunnelCore core}) generateWithFallback(
    ServerNode node, {
    TunnelCore? core,
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    ServerNode? relayNode,
    int? tunMtu,
  }) {
    final preferred = core ?? TunnelCoreSelector.current;
    try {
      return (
        configJson: generate(
          node,
          core: preferred,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          relayNode: relayNode,
          tunMtu: tunMtu,
        ),
        core: preferred,
      );
    } on ConfigGenerationException {
      if (preferred != TunnelCore.shoes ||
          TunnelCoreSelector.hasExplicitChoice) {
        rethrow;
      }
      return (
        configJson: generate(
          node,
          core: TunnelCore.singBox,
          splitRules: splitRules,
          ruleSets: ruleSets,
          routing: routing,
          relayNode: relayNode,
          tunMtu: tunMtu,
        ),
        core: TunnelCore.singBox,
      );
    }
  }

  /// Ядро для новой сессии и причина этого выбора.
  ///
  /// Сессия не может сменить ядро на лету (служба Windows отклоняет reload с
  /// другим ядром), поэтому решение принимается один раз — по всем каналам
  /// узла, релеям и правилам. Явный выбор пользователя не подменяется.
  /// Первая же найденная причина и объясняет отказ от shoes.
  static TunnelCoreChoice chooseSessionCore({
    required TunnelCore preferred,
    required List<ServerNode> candidates,
    List<ServerNode> relays = const <ServerNode>[],
    List<SplitRule> splitRules = const <SplitRule>[],
    List<LocalRuleSetRef> ruleSets = const <LocalRuleSetRef>[],
    RoutingSnapshot? routing,
    int? tunMtu,
  }) {
    final explicit = TunnelCoreSelector.hasExplicitChoice;
    if (preferred != TunnelCore.shoes) {
      // Хотели shoes, а селектор отдал sing-box — shoes недоступен на
      // устройстве, даже если его выбрали вручную. Журнал должен видеть
      // именно это, а не «выбран вручную».
      return TunnelCoreChoice(
        preferred,
        TunnelCoreSelector.requestedCore == TunnelCore.shoes
            ? TunnelCoreChoiceReason.shoesUnavailable
            : explicit
                ? TunnelCoreChoiceReason.userChoice
                : TunnelCoreChoiceReason.platformDefault,
      );
    }
    if (explicit) {
      return const TunnelCoreChoice(
        TunnelCore.shoes,
        TunnelCoreChoiceReason.userChoice,
      );
    }
    final capabilities = TunnelCore.shoes.capabilities;
    for (final candidate in candidates) {
      for (final relay in <ServerNode?>[null, ...relays]) {
        if (!_keepsDpiCamouflage(capabilities, candidate.protocol) ||
            (relay != null &&
                !_keepsDpiCamouflage(capabilities, relay.protocol))) {
          return const TunnelCoreChoice.fallback(
            TunnelCoreChoiceReason.realityCamouflage,
          );
        }
        try {
          generate(
            candidate,
            core: TunnelCore.shoes,
            splitRules: splitRules,
            ruleSets: ruleSets,
            routing: routing,
            relayNode: relay,
            tunMtu: tunMtu,
          );
        } on ConfigGenerationException catch (e) {
          return TunnelCoreChoice.fallback(_fallbackReason(e.failure));
        }
      }
    }
    return const TunnelCoreChoice(
      TunnelCore.shoes,
      TunnelCoreChoiceReason.preferred,
    );
  }

  /// Причина запасного ядра по классу отказа генератора.
  ///
  /// Соответствие полное: новый класс отказа не скомпилируется, пока его
  /// не добавят и в причину выбора (её увидит журнал и диагностика).
  static TunnelCoreChoiceReason _fallbackReason(
    ConfigGenerationFailure failure,
  ) =>
      switch (failure) {
        ConfigGenerationFailure.unsupportedProtocol =>
          TunnelCoreChoiceReason.unsupportedProtocol,
        ConfigGenerationFailure.unsupportedRouting =>
          TunnelCoreChoiceReason.unsupportedRouting,
        ConfigGenerationFailure.unsupportedDns =>
          TunnelCoreChoiceReason.unsupportedDns,
        ConfigGenerationFailure.other => TunnelCoreChoiceReason.other,
      };

  /// Сохраняет ли ядро незаметность протокола, который без неё теряет
  /// устойчивость к сетевым фильтрам (Reality — поведение браузера и дробление TLS).
  static bool _keepsDpiCamouflage(
    TunnelCoreCapabilities capabilities,
    ProtocolType protocol,
  ) =>
      protocol != ProtocolType.vlessReality ||
      (capabilities.supportsBrowserFingerprint &&
          capabilities.supportsTlsFragmentation);

  /// Может ли ядро [core] (по умолчанию — выбранное флагом) собрать конфиг для [node].
  static bool canGenerate(
    ServerNode node, {
    TunnelCore? core,
    ServerNode? relayNode,
  }) {
    final effective = core ?? TunnelCoreSelector.current;
    if (!effective.capabilities.protocols.contains(node.protocol)) {
      return false;
    }
    if (relayNode != null &&
        !effective.capabilities.protocols.contains(relayNode.protocol)) {
      return false;
    }
    return switch (effective) {
      TunnelCore.singBox => SingBoxConfigGenerator.canGenerate(
          node,
          relayNode: relayNode,
        ),
      TunnelCore.shoes => ShoesConfigGenerator.canGenerate(
          node,
          relayNode: relayNode,
        ),
    };
  }

  /// Фильтры приложений Android для конфигурации на ядре [core].
  ///
  /// sing-box применяет правила приложений внутри ядра — фильтры пусты.
  /// shoes — через `VpnService.Builder` (см. `ShoesRoutingBuilder.appFilters`);
  /// блокирующее правило приложения бросает [ConfigGenerationException].
  static TunAppFilters appFilters({
    TunnelCore? core,
    RoutingSnapshot? routing,
    List<SplitRule> splitRules = const <SplitRule>[],
  }) {
    final effective = core ?? TunnelCoreSelector.current;
    return switch (effective) {
      TunnelCore.singBox => const TunAppFilters(),
      TunnelCore.shoes when TunnelCore.isShoesDesktopPlatform =>
        const TunAppFilters(),
      TunnelCore.shoes => ShoesRoutingBuilder.appFilters(
          routing: routing,
          splitRules: splitRules,
        ),
    };
  }
}
