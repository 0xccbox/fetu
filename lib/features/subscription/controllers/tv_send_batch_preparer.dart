/// Подготовка пакета подписок (валидация, выпуск отдельных ключей для ТВ).
library;

import '../models/share_models.dart';
import '../services/device_key_issuer.dart';
import '../services/subscription_url_policy.dart';
import '../services/vpn_subscription_url.dart';

/// Код ошибки UI при подготовке или отправке пакета провайдеров.
enum TvSendError {
  /// Пустой адрес в режиме «Другая ссылка».
  emptyUrl,

  /// Недопустимая схема URL.
  invalidScheme,

  /// Не отмечено ни одного провайдера.
  noneSelected,

  /// На тарифе нет свободного места, нужно выбрать устройство для замены.
  noFreeSlot,

  /// Нужно выбрать конкретное устройство для замены.
  pickReplace,

  /// Текущий ключ не имеет права выпускать ключи для новых устройств.
  issueNotAllowed,

  /// Сервер выдачи ключей недоступен.
  issueUnavailable,

  /// Получатель отклонил переданный кадр.
  rejected,

  /// Получатель отклонил 4-значный код проверки.
  sasDeclined,

  /// Время проверки кода истекло или связь прервалась.
  sasTimeout,

  /// Сбой сети (подсказка берётся из диагностики).
  network,
}

/// Кэшированный результат выпуска отдельного ключа `hk_` для провайдера.
typedef IssuedShareKeyEntry = ({
  String url,
  bool issued,
  String deviceName,
  bool issueNew,
  int? replaceId,
});

/// Результат подготовки пакета провайдеров к отправке.
sealed class TvBatchPrepResult {
  const TvBatchPrepResult();
}

/// Пакет успешно собран.
final class TvBatchReady extends TvBatchPrepResult {
  /// Создаёт готовый пакет.
  const TvBatchReady(this.items);

  /// Элементы к отправке.
  final List<ShareItemPayload> items;
}

/// Во время сборки возникла ошибка (возможно, закончились места тарифа).
final class TvBatchFailed extends TvBatchPrepResult {
  /// Создаёт ошибку сборки.
  const TvBatchFailed(
    this.error, {
    this.replaceProviderId,
    this.replaceable = const <ReplaceableDevice>[],
  });

  /// Причина.
  final TvSendError error;

  /// ID провайдера, у которого закончились места тарифа.
  final String? replaceProviderId;

  /// Список устройств для замены.
  final List<ReplaceableDevice> replaceable;
}

/// Подбирает стартовую выборку провайдеров, пропуская истёкшие подписки.
Set<String> pickInitialShareProviderIds(
  List<ShareableProvider> options,
  Set<String>? preferred,
) {
  if (options.isEmpty) return <String>{};
  if (preferred != null && preferred.isNotEmpty) {
    final matches =
        options.where((p) => preferred.contains(p.id)).map((p) => p.id).toSet();
    if (matches.isNotEmpty) return matches;
  }
  final active = options.where((p) => !p.isExpired);
  return <String>{(active.isNotEmpty ? active.first : options.first).id};
}

/// Возвращает выбранные элементы для сохранения в зашифрованный `.fetu`.
TvBatchPrepResult selectProvidersForBundle({
  required bool customMode,
  required String customUrlRaw,
  required List<ShareableProvider> options,
  required Set<String> selectedIds,
}) {
  if (customMode) {
    final clean = VpnSubscriptionUrl.sanitizeUrl(customUrlRaw);
    if (clean.isEmpty) return const TvBatchFailed(TvSendError.emptyUrl);
    if (!SubscriptionUrlPolicy.isAllowed(clean)) {
      return const TvBatchFailed(TvSendError.invalidScheme);
    }
    return TvBatchReady(<ShareItemPayload>[
      ShareItemPayload(id: 'custom', name: '', url: clean),
    ]);
  }
  final chosen = options.where((p) => selectedIds.contains(p.id)).toList();
  if (chosen.isEmpty) return const TvBatchFailed(TvSendError.noneSelected);
  return TvBatchReady([
    for (final p in chosen)
      ShareItemPayload(
        id: p.id,
        name: p.name,
        url: p.url,
        serverCount: p.serverCount,
        countries: p.countries,
      ),
  ]);
}

/// Собирает [ShareItemPayload] для отправки, при необходимости выпуская отдельные ключи.
Future<TvBatchPrepResult> prepareTvShareBatch({
  required bool customMode,
  required String customUrlRaw,
  required List<ShareableProvider> options,
  required Set<String> selectedIds,
  required bool issueNew,
  required String deviceName,
  required DeviceKeyIssuer issuer,
  required Map<String, String> idempotencyKeys,
  required Map<String, IssuedShareKeyEntry> issuedCache,
  required String? replaceProviderId,
  required List<ReplaceableDevice> replaceable,
  required int? replaceId,
}) async {
  if (customMode) {
    final clean = VpnSubscriptionUrl.sanitizeUrl(customUrlRaw);
    if (clean.isEmpty) return const TvBatchFailed(TvSendError.emptyUrl);
    if (!SubscriptionUrlPolicy.isAllowed(clean)) {
      return const TvBatchFailed(TvSendError.invalidScheme);
    }
    return TvBatchReady(<ShareItemPayload>[
      ShareItemPayload(id: 'custom', name: '', url: clean),
    ]);
  }
  final chosen = options.where((p) => selectedIds.contains(p.id)).toList();
  if (chosen.isEmpty) return const TvBatchFailed(TvSendError.noneSelected);

  final items = <ShareItemPayload>[];
  for (final provider in chosen) {
    var targetUrl = provider.url;
    var issued = false;
    final effectiveReplaceId =
        replaceProviderId == provider.id ? replaceId : null;
    final own = issueNew && provider.supportsDeviceKey
        ? OwnKeyRef.tryParse(provider.url)
        : null;
    if (own != null) {
      final cached = issuedCache[provider.id];
      if (cached != null &&
          cached.issueNew == issueNew &&
          cached.deviceName == deviceName &&
          cached.replaceId == effectiveReplaceId) {
        targetUrl = cached.url;
        issued = cached.issued;
      } else {
        if (replaceProviderId == provider.id &&
            replaceable.isNotEmpty &&
            replaceId == null) {
          return TvBatchFailed(
            TvSendError.pickReplace,
            replaceProviderId: replaceProviderId,
            replaceable: replaceable,
          );
        }
        try {
          final scopeKey = '${provider.id}|${effectiveReplaceId ?? "new"}';
          final idKey = idempotencyKeys.putIfAbsent(
            scopeKey,
            DeviceKeyIssuer.newIdempotencyKey,
          );
          final res = await issuer.issue(
            own: own,
            idempotencyKey: idKey,
            deviceName: deviceName,
            replaceKeyId: effectiveReplaceId,
          );
          targetUrl = res.url;
          issued = true;
          issuedCache[provider.id] = (
            url: targetUrl,
            issued: issued,
            deviceName: deviceName,
            issueNew: issueNew,
            replaceId: effectiveReplaceId,
          );
        } on DeviceKeyIssueException catch (e) {
          if (e.failure == DeviceKeyIssueFailure.noFreeSlot) {
            return TvBatchFailed(
              TvSendError.noFreeSlot,
              replaceProviderId: provider.id,
              replaceable: e.replaceable,
            );
          }
          return TvBatchFailed(
            e.failure == DeviceKeyIssueFailure.notAllowed
                ? TvSendError.issueNotAllowed
                : TvSendError.issueUnavailable,
          );
        }
      }
    }
    items.add(
      ShareItemPayload(
        id: provider.id,
        name: provider.name,
        url: targetUrl,
        serverCount: provider.serverCount,
        countries: provider.countries,
        issuedNewKey: issued,
      ),
    );
  }
  return TvBatchReady(items);
}
