part of 'subscription_controller.dart';

/// Удаление активной подписки и связанного кэша правил.
///
/// Вынесено из [SubscriptionController], чтобы основной файл оставался в
/// пределах лимита строк; доступ к приватному состоянию сохраняется.
Future<void> _removeSubscription(SubscriptionController controller) async {
  controller._generation++;
  final removeSaved = !controller._sessionOnly && !controller._restoreFailed;
  if (removeSaved) {
    final deleted = await SubscriptionStorageCodec.deleteSafe(
      controller._storage,
      key: controller._storageKey,
    );
    if (!deleted) {
      // Запись на диске осталась: не показываем её удалённой. Иначе после
      // перезапуска подписка вернулась бы, а пользователь считал бы её
      // удалённой.
      controller._errorMessage = 'Не удалось удалить подписку';
      controller._errorCode = SubscriptionError.saveFailed;
      controller._notify();
      return;
    }
  }
  final ruleSets = controller.routingRuleSets;
  controller._subscription = null;
  controller._subscriptionUrl = null;
  controller._fallbackUrls = const <String>[];
  controller._lastUpdatedAt = null;
  controller._headerIntervalSeconds = null;
  controller._sessionOnly = false;
  controller._signatureVerified = false;
  controller._savedSubscriptionExpired = false;
  controller._restoreFailed = false;
  controller._ruleSets = RuleSetSyncOutcome.empty;
  controller._errorMessage = null;
  controller._errorCode = null;
  controller._refreshStatusTimer?.cancel();
  controller._refreshStatus = null;
  controller._updater?.stop();
  final cache = controller._ruleSetCache;
  if (cache != null) {
    for (final set in ruleSets) {
      try {
        await cache.invalidate(set.id, url: set.url);
      } catch (_) {
        // Кэш правил не должен мешать удалению подписки.
      }
    }
  }
  controller._notify();
}
