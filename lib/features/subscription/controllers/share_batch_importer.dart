/// Общий обработчик входящего пакета подписок (защищает от дублей и гонок слотов).
library;

import '../models/share_models.dart';
import '../models/subscription_error.dart';
import '../services/vpn_subscription_url.dart';
import 'providers_controller.dart';

/// Убирает дубли по `id` и каноническому URL, сохраняя порядок первого появления.
List<ShareItemPayload> deduplicateIncomingBatch(
  List<ShareItemPayload> batch,
) {
  final unique = <ShareItemPayload>[];
  final seenIds = <String>{};
  final seenUrls = <String>{};
  for (final item in batch) {
    final canonical = canonicalSubscriptionUrl(item.url);
    if (seenIds.add(item.id) && seenUrls.add(canonical)) {
      unique.add(item);
    }
  }
  return unique;
}

/// Обрабатывает пакет [items] с проверкой лимита 9 провайдеров и живым прогрессом.
Future<void> runIncomingSubscriptionBatch({
  required List<ShareItemPayload> items,
  required ProvidersController providers,
  required Future<bool> Function(List<ShareItemPayload> batch) confirmBatch,
  required bool Function() isCancelled,
  required Future<void> Function(List<ShareItemProgress> progress) onProgress,
}) async {
  final initial = [
    for (final item in items)
      ShareItemProgress(
        id: item.id,
        name: item.name,
        status: ShareItemStatus.pending,
      ),
  ];
  await onProgress(initial);

  final allowed = await confirmBatch(items);
  if (!allowed || isCancelled()) {
    await onProgress([
      for (final item in items)
        ShareItemProgress(
          id: item.id,
          name: item.name,
          status: ShareItemStatus.failed,
          errorCode: 'cancelled',
        ),
    ]);
    return;
  }

  for (final item in items) {
    if (isCancelled()) break;
    final cleanUrl = VpnSubscriptionUrl.sanitizeUrl(item.url);
    final canonical = canonicalSubscriptionUrl(cleanUrl);
    final existed = providers.all.any(
      (c) =>
          c.subscriptionUrl != null &&
          canonicalSubscriptionUrl(c.subscriptionUrl!) == canonical,
    );
    final loading = ShareItemProgress(
      id: item.id,
      name: item.name,
      status: ShareItemStatus.loading,
    );
    await onProgress([loading]);

    final hasFreeSlot = !providers.primaryOccupied || providers.canAddExtra;
    if (!existed && !hasFreeSlot) {
      await onProgress([
        loading.copyWith(status: ShareItemStatus.limitReached),
      ]);
      continue;
    }

    final SubscriptionError? err = await providers.addFromUrl(cleanUrl);
    await onProgress([
      loading.copyWith(
        status: err == null
            ? (existed ? ShareItemStatus.updated : ShareItemStatus.added)
            : (err == SubscriptionError.limitReached
                ? ShareItemStatus.limitReached
                : ShareItemStatus.failed),
        errorCode: err?.name,
      ),
    ]);
  }
}
