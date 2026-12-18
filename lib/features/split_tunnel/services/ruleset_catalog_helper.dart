/// Чистая логика каталога геобаз и пользовательских `.srs`-ссылок.
///
/// Выделена из [SplitTunnelController] для соблюдения SRP и ограничения
/// размера файлов (`architecture_check`).
library;

import '../models/custom_rule_set.dart';
import '../models/provider_routing_profile.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_set_source_spec.dart';
import 'regional_pack_catalog.dart';
import 'routing_snapshot_builder.dart';

/// Сводка готовности геобаз каталога для выбранного региона.
class GeoBasesSummary {
  /// Создаёт сводку.
  const GeoBasesSummary({
    required this.readyCount,
    required this.totalCount,
    required this.hasFailures,
  });

  /// Сколько геобаз (пакетов с `.srs`) полностью скачано и готово на диске.
  final int readyCount;

  /// Общее число пакетов с `.srs` для текущего региона.
  final int totalCount;

  /// Есть ли пакеты, которые не удалось скачать без VPN.
  final bool hasFailures;

  /// Все ли доступные геобазы скачаны.
  bool get allReady => totalCount > 0 && readyCount >= totalCount;
}

/// Ошибка валидации пользовательской `.srs`-ссылки.
enum CustomRuleSetValidationError {
  /// Пустая ссылка.
  emptyUrl,

  /// Допускается только HTTPS-ссылка с корректным доменом.
  invalidHttpsUrl,

  /// Такая ссылка уже добавлена.
  duplicateUrl,

  /// Достигнут лимит пользовательских списков.
  limitReached,
}

/// Результат проверки новой пользовательской `.srs`-ссылки.
class CustomRuleSetDraftResult {
  /// Успешно созданный объект.
  const CustomRuleSetDraftResult.ok(this.entry) : error = null;

  /// Ошибка валидации.
  const CustomRuleSetDraftResult.error(this.error) : entry = null;

  /// Готовая запись.
  final CustomRuleSet? entry;

  /// Код ошибки.
  final CustomRuleSetValidationError? error;
}

/// Вспомогательные функции каталога геобаз `.srs` и профилей провайдеров.
abstract final class RuleSetCatalogHelper {
  /// Нормализует регион каталога: при глобальном коде показывает списки по умолчанию (`RU`).
  static String effectiveCatalogRegion(String regionCode) =>
      regionCode.trim().toUpperCase() == 'GLOBAL' ? 'RU' : regionCode;

  /// Собирает `.srs`-дескрипторы видимых для [mode] пакетов каталога и своих списков.
  static List<RuleSetSourceSpec> collectCatalogAndCustomSources({
    required String regionCode,
    required RoutingMode mode,
    required List<CustomRuleSet> customRuleSets,
  }) =>
      List.unmodifiable([
        for (final pack in RegionalPackCatalog.packsForRegion(
          effectiveCatalogRegion(regionCode),
        ))
          if (isCatalogPackVisibleInMode(pack, mode))
            ...pack.effectiveRuleSetSources,
        for (final custom in customRuleSets)
          if (custom.enabled) ...custom.toRoutingPack().effectiveRuleSetSources,
      ]);

  /// Показывать ли пакет каталога в выбранном [mode] на вкладке «Списки».
  static bool isCatalogPackVisibleInMode(
    RoutingPack pack,
    RoutingMode mode,
  ) {
    if (pack.id == RegionalPackCatalog.adsBlockId) return false;
    if (!RoutingSnapshotBuilder.isActionEffectiveInMode(pack.action, mode)) {
      return false;
    }
    final catalogProxy = pack.source == RoutingPackSource.catalog &&
        pack.action == RuleAction.proxy;
    return !catalogProxy || mode == RoutingMode.selective;
  }

  /// Короткое описание одного `.srs`-источника для пользователя:
  /// имя файла и репозиторий, откуда он скачивается.
  static String sourceFileLabel(RuleSetSourceSpec source) {
    final url = source.primaryUrl;
    final uri = Uri.tryParse(url);
    final file =
        uri == null || uri.pathSegments.isEmpty ? url : uri.pathSegments.last;
    final repo = _sourceRepoLabel(uri);
    return repo.isEmpty ? file : '$file · $repo';
  }

  static String _sourceRepoLabel(Uri? uri) {
    if (uri == null) return '';
    final segments = uri.pathSegments;
    final gh = segments.indexOf('gh');
    if (gh >= 0 && segments.length > gh + 2) {
      final repo = segments[gh + 2].split('@').first;
      return '${segments[gh + 1]}/$repo';
    }
    if (uri.host.contains('githubusercontent') && segments.length >= 2) {
      return '${segments[0]}/${segments[1]}';
    }
    return uri.host;
  }

  /// Суммарный размер скачанных `.srs`-файлов пакета [pack] в КБ (или null).
  static int? packTotalSizeKb(RoutingPack pack, Map<String, int> sizesKb) {
    var total = 0;
    var hasAny = false;
    for (final s in pack.effectiveRuleSetSources) {
      final kb = sizesKb[s.id];
      if (kb != null) {
        total += kb;
        hasAny = true;
      }
    }
    return hasAny ? total : null;
  }

  /// Агрегирует статус загрузки `.srs`-файлов для одного [RoutingPack].
  static PackSyncStatus packSyncStatus(
    RoutingPack pack, {
    required Map<String, PackSyncStatus> providerStatuses,
    required Map<String, PackSyncStatus> catalogStatuses,
  }) {
    if (!pack.hasRemoteRuleSet) return PackSyncStatus.inlineOnly;
    final statuses = <PackSyncStatus>[
      for (final source in pack.effectiveRuleSetSources)
        if (pack.source == RoutingPackSource.provider)
          providerStatuses[source.id] ??
              providerStatuses[pack.id] ??
              PackSyncStatus.pending
        else
          catalogStatuses[source.id] ?? PackSyncStatus.pending,
    ];
    return aggregateStatuses(statuses);
  }

  /// Агрегирует статус `.srs` для целого профиля провайдера [profile].
  static PackSyncStatus profileSyncStatus(
    ProviderRoutingProfile profile, {
    required Map<String, PackSyncStatus> activeProviderStatuses,
  }) {
    if (!profile.hasRules) return PackSyncStatus.inlineOnly;
    final remotePacks = [
      for (final pack in profile.packs)
        if (pack.hasRemoteRuleSet) pack,
    ];
    if (remotePacks.isEmpty) return PackSyncStatus.inlineOnly;
    final merged = {
      ...profile.statuses,
      if (profile.isActiveForRouting) ...activeProviderStatuses,
    };
    return aggregateStatuses([
      for (final pack in remotePacks)
        packSyncStatus(
          pack,
          providerStatuses: merged,
          catalogStatuses: const <String, PackSyncStatus>{},
        ),
    ]);
  }

  /// Сводка готовности видимых геобаз для региона [regionCode] и режима [mode].
  static GeoBasesSummary summarizeGeoBases({
    required String regionCode,
    required RoutingMode mode,
    required Map<String, PackSyncStatus> catalogStatuses,
  }) {
    final packs = [
      for (final pack in RegionalPackCatalog.packsForRegion(
        effectiveCatalogRegion(regionCode),
      ))
        if (pack.hasRemoteRuleSet && isCatalogPackVisibleInMode(pack, mode))
          pack,
    ];
    var readyCount = 0;
    var hasFailures = false;
    for (final pack in packs) {
      final status = packSyncStatus(
        pack,
        providerStatuses: const <String, PackSyncStatus>{},
        catalogStatuses: catalogStatuses,
      );
      if (status == PackSyncStatus.ready ||
          status == PackSyncStatus.lkgFallback) {
        readyCount++;
      } else if (status == PackSyncStatus.failed) {
        hasFailures = true;
      }
    }
    return GeoBasesSummary(
      readyCount: readyCount,
      totalCount: packs.length,
      hasFailures: hasFailures,
    );
  }

  /// Проверяет и собирает [CustomRuleSet] из пользовательского ввода.
  ///
  /// Правила проверки совпадают с `RuleSetCacheManager` (`SubscriptionUrlPolicy`
  /// HTTPS-only: без `user:pass@`, пробелов, управляющих символов и битых портов).
  static CustomRuleSetDraftResult createCustomDraft({
    required String rawUrl,
    required RuleAction action,
    String? rawName,
    bool isIpOnly = false,
    required List<CustomRuleSet> existing,
    required int maxCount,
    required int timestampMicros,
  }) {
    if (existing.length >= maxCount) {
      return const CustomRuleSetDraftResult.error(
        CustomRuleSetValidationError.limitReached,
      );
    }
    final cleanUrl = rawUrl.trim();
    if (cleanUrl.isEmpty) {
      return const CustomRuleSetDraftResult.error(
        CustomRuleSetValidationError.emptyUrl,
      );
    }
    if (RegExp(r'\s').hasMatch(cleanUrl)) {
      return const CustomRuleSetDraftResult.error(
        CustomRuleSetValidationError.invalidHttpsUrl,
      );
    }
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null ||
        uri.scheme.toLowerCase() != 'https' ||
        !uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        uri.authority.contains('@') ||
        uri.host.trim().isEmpty ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
      return const CustomRuleSetDraftResult.error(
        CustomRuleSetValidationError.invalidHttpsUrl,
      );
    }
    final normalizedUrl = uri.removeFragment().toString();
    if (existing.any((item) => item.url == normalizedUrl)) {
      return const CustomRuleSetDraftResult.error(
        CustomRuleSetValidationError.duplicateUrl,
      );
    }
    final trimmedName = rawName?.trim() ?? '';
    return CustomRuleSetDraftResult.ok(
      CustomRuleSet(
        id: 'custom:$timestampMicros',
        name: trimmedName.isEmpty
            ? CustomRuleSet.inferNameFromUrl(normalizedUrl)
            : trimmedName,
        url: normalizedUrl,
        action: action,
        isIpOnly: isIpOnly,
      ),
    );
  }

  /// Объединяет несколько статусов `.srs` в один понятный итог.
  static PackSyncStatus aggregateStatuses(List<PackSyncStatus> statuses) {
    if (statuses.isEmpty) return PackSyncStatus.inlineOnly;
    if (statuses.every((s) => s == PackSyncStatus.ready)) {
      return PackSyncStatus.ready;
    }
    if (statuses.every((s) => s == PackSyncStatus.failed)) {
      return PackSyncStatus.failed;
    }
    if (statuses.every(
      (s) => s == PackSyncStatus.ready || s == PackSyncStatus.lkgFallback,
    )) {
      return PackSyncStatus.lkgFallback;
    }
    if (statuses.any((s) => s == PackSyncStatus.failed)) {
      return PackSyncStatus.failed;
    }
    return PackSyncStatus.pending;
  }
}
