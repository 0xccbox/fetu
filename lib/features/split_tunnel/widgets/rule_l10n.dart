/// Локализованные названия типов, действий, режимов, регионов и пакетов
/// Split Tunneling (AGENTS.md, правило 14: модели не хранят строки UI).
library;

import 'package:fetu/l10n/app_localizations.dart';

import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_type.dart';
import '../services/regional_pack_catalog.dart';

extension RuleTypeL10n on RuleType {
  /// Отображаемое название типа правила.
  String label(AppLocalizations l10n) => switch (this) {
        RuleType.domain => l10n.ruleTypeDomain,
        RuleType.domainSuffix => l10n.ruleTypeDomainSuffix,
        RuleType.domainKeyword => l10n.ruleTypeKeyword,
        RuleType.domainRegex => l10n.ruleTypeRegex,
        RuleType.ipCidr => l10n.ruleTypeCidr,
        RuleType.geoip => l10n.ruleTypeGeoip,
        RuleType.app => l10n.ruleTypeApp,
        RuleType.process => l10n.ruleTypeProcess,
      };

  /// Подсказка-пример паттерна для поля ввода.
  String hint(AppLocalizations l10n) => switch (this) {
        RuleType.domain => l10n.ruleTypeDomainHint,
        RuleType.domainSuffix => l10n.ruleTypeDomainSuffixHint,
        RuleType.domainKeyword => l10n.ruleTypeKeywordHint,
        RuleType.domainRegex => l10n.ruleTypeRegexHint,
        RuleType.ipCidr => l10n.ruleTypeCidrHint,
        RuleType.geoip => l10n.ruleTypeGeoipHint,
        RuleType.app => l10n.ruleTypeAppHint,
        RuleType.process => l10n.ruleTypeProcessHint,
      };
}

extension RuleActionL10n on RuleAction {
  /// Отображаемое название действия.
  String label(AppLocalizations l10n) => switch (this) {
        RuleAction.proxy => l10n.ruleActionProxy,
        RuleAction.direct => l10n.ruleActionDirect,
        RuleAction.block => l10n.ruleActionBlock,
        RuleAction.server => l10n.ruleActionServer,
      };

  /// Причина, по которой правило сейчас ничего не меняет (или приостановлено).
  String? inactiveReason(
    AppLocalizations l10n,
    RoutingMode mode, {
    bool strictIsolation = false,
  }) {
    if (strictIsolation) {
      return this == RuleAction.block ? null : l10n.routingPackInactive;
    }
    if (mode == RoutingMode.global && this == RuleAction.proxy) {
      return l10n.routingRuleAlreadyViaVpn;
    }
    if (mode == RoutingMode.selective && this == RuleAction.direct) {
      return l10n.routingRuleAlreadyDirect;
    }
    return null;
  }
}

extension RoutingModeL10n on RoutingMode {
  /// Полное название режима для карточки выбора.
  String title(AppLocalizations l10n) => switch (this) {
        RoutingMode.global => l10n.routingModeGlobalTitle,
        RoutingMode.smart => l10n.routingModeSmartTitle,
        RoutingMode.selective => l10n.routingModeSelectiveTitle,
      };

  /// Понятное описание режима без сетевого жаргона.
  String description(AppLocalizations l10n) => switch (this) {
        RoutingMode.global => l10n.routingModeGlobalDesc,
        RoutingMode.smart => l10n.routingModeSmartDesc,
        RoutingMode.selective => l10n.routingModeSelectiveDesc,
      };

  /// Короткая подпись режима для капсулы на экране настроек.
  String shortLabel(AppLocalizations l10n) => switch (this) {
        RoutingMode.global => l10n.routingModeGlobalShort,
        RoutingMode.smart => l10n.routingModeSmartShort,
        RoutingMode.selective => l10n.routingModeSelectiveShort,
      };
}

extension PackSyncStatusL10n on PackSyncStatus {
  /// Короткий статус кэша `.srs` для расширенного режима.
  String label(AppLocalizations l10n) => switch (this) {
        PackSyncStatus.ready => l10n.routingPackStatusReady,
        PackSyncStatus.pending => l10n.routingPackStatusPending,
        PackSyncStatus.lkgFallback => l10n.routingPackStatusLkg,
        PackSyncStatus.failed => l10n.routingPackStatusFailed,
        PackSyncStatus.inlineOnly => l10n.routingPackStatusInline,
      };
}

extension RoutingPackL10n on RoutingPack {
  /// Отображаемое название пакета (приоритет у названия провайдера).
  String localizedTitle(AppLocalizations l10n) {
    final custom = title?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    if (id.startsWith(RegionalPackCatalog.regionalPrefix)) {
      return l10n.routingPackRegionTitle(regionCode.regionLabel(l10n));
    }
    if (source == RoutingPackSource.provider && id.endsWith('inline_rules')) {
      return l10n.routingPackProviderInlineTitle;
    }
    return switch (id) {
      RegionalPackCatalog.adsBlockId => l10n.routingPackAdsTitle,
      RegionalPackCatalog.rknUnblockId => l10n.routingPackRknTitle,
      RegionalPackCatalog.aiServicesId => l10n.routingPackAiTitle,
      RegionalPackCatalog.streamingMediaId => l10n.routingPackStreamingTitle,
      _ => id,
    };
  }

  /// Отображаемое описание пакета.
  String localizedDescription(AppLocalizations l10n) {
    final custom = description?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    if (id.startsWith(RegionalPackCatalog.regionalPrefix)) {
      return l10n.routingPackRegionDesc;
    }
    if (source == RoutingPackSource.provider && id.endsWith('inline_rules')) {
      return l10n.routingPackProviderInlineDesc;
    }
    return switch (id) {
      RegionalPackCatalog.adsBlockId => l10n.routingPackAdsDesc,
      RegionalPackCatalog.rknUnblockId => l10n.routingPackRknDesc,
      RegionalPackCatalog.aiServicesId => l10n.routingPackAiDesc,
      RegionalPackCatalog.streamingMediaId => l10n.routingPackStreamingDesc,
      _ => source == RoutingPackSource.provider
          ? l10n.routingPackProviderDefaultDesc
          : '',
    };
  }
}

/// Локализованные названия/описания пресетов и кодов регионов.
extension PresetL10n on String {
  /// Отображаемое название страны/региона по ISO-коду.
  String regionLabel(AppLocalizations l10n) => switch (toUpperCase()) {
        'RU' => l10n.routingRegionRu,
        'TR' => l10n.routingRegionTr,
        'IR' => l10n.routingRegionIr,
        'CN' => l10n.routingRegionCn,
        'KZ' => l10n.routingRegionKz,
        'BY' => l10n.routingRegionBy,
        'AE' => l10n.routingRegionAe,
        _ => l10n.routingRegionGlobal,
      };

  /// Название пресета.
  String presetTitle(AppLocalizations l10n) => switch (this) {
        'ru_direct' => l10n.presetRuDirectTitle,
        'blocked_proxy' => l10n.presetBlockedProxyTitle,
        'ads_block' => l10n.presetAdsBlockTitle,
        'social_proxy' => l10n.presetSocialProxyTitle,
        _ => this,
      };

  /// Описание пресета.
  String presetDescription(AppLocalizations l10n) => switch (this) {
        'ru_direct' => l10n.presetRuDirectDescription,
        'blocked_proxy' => l10n.presetBlockedProxyDescription,
        'ads_block' => l10n.presetAdsBlockDescription,
        'social_proxy' => l10n.presetSocialProxyDescription,
        _ => '',
      };
}
