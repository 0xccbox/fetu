import 'dart:async';

import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_health_controller.dart';
import '../../servers/models/server_health.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription_node.dart';

int _healthNoticeRunId = 0;
Timer? _activeSlowNoticeTimer;

/// Отменяет отложенный прогресс и итоговое уведомление предыдущей проверки,
/// чтобы они не перетёрли более свежее сообщение об ошибке обновления.
void cancelPendingHealthNotice() {
  _healthNoticeRunId++;
  _activeSlowNoticeTimer?.cancel();
  _activeSlowNoticeTimer = null;
}

/// Возвращает ключи активных провайдеров, чьи секции сейчас видны в окне
/// [topInset]..[viewportHeight] (включая верхнего провайдера, чья шапка ушла
/// за край, но его серверы всё ещё находятся над следующим провайдером).
Set<String> visibleProviderKeys(
  Map<String, GlobalKey> sectionKeys,
  List<String> orderedKeys,
  double viewportHeight, {
  double topInset = 0,
}) {
  final visible = <String>{};
  String? aboveViewport;
  double? firstBelowTop;
  for (final key in orderedKeys) {
    final renderObject = sectionKeys[key]?.currentContext?.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      continue;
    }
    final top = renderObject.localToGlobal(Offset.zero).dy;
    if (top < topInset) {
      aboveViewport = key;
    } else if (top < viewportHeight) {
      visible.add(key);
      firstBelowTop ??= top;
    }
  }
  if (aboveViewport != null &&
      (firstBelowTop == null || firstBelowTop > topInset + 24)) {
    visible.add(aboveViewport);
  }
  if (visible.isEmpty && orderedKeys.isNotEmpty) {
    visible.add(orderedKeys.first);
  }
  return visible;
}

/// Запускает проверку доступности серверов и показывает компактный итог в шапке.
///
/// [providerKey] — проверить только этого провайдера; null — всех активных
/// провайдеров. [priorityOwners] задаёт видимых на экране провайдеров, которые
/// пойдут первыми в общей очереди; [reuseIfFreshWithin] пропускает повторную
/// проверку свежих результатов при массовом обновлении. [quiet] пропускает
/// мгновенное «Проверяем серверы…» после ручной протяжки вниз. При
/// [refreshCompleted] = `true` (все подписки обновились успешно) объединяет
/// обновление и проверку в одну итоговую пилюлю «Обновлено · X из Y» (по
/// знаменателю проверяемых серверов, без UDP-only), а если проверка длится
/// дольше [ServerConstants.slowHealthNoticeDelay], показывает короткое
/// «Проверяем: N». При [showNotice] = `false` обновляет только точки на флагах.
Future<void> checkServersAndShowResult(
  BuildContext context, {
  String? providerKey,
  Set<String> priorityOwners = const {},
  Duration? reuseIfFreshWithin,
  bool quiet = false,
  bool refreshCompleted = false,
  bool showNotice = true,
}) async {
  final runId = showNotice ? ++_healthNoticeRunId : _healthNoticeRunId;
  if (showNotice) {
    _activeSlowNoticeTimer?.cancel();
    _activeSlowNoticeTimer = null;
  }
  bool canShowNotice() =>
      showNotice &&
      runId == _healthNoticeRunId &&
      context.mounted &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  final l10n = AppLocalizations.of(context)!;
  final providers = context.read<ProvidersController>();
  final health = context.read<ServerHealthController?>();
  if (health == null) {
    if (refreshCompleted && canShowNotice()) {
      AppNoticeHost.show(
        context,
        AppNoticeData(message: l10n.providersRefreshDone),
      );
    }
    return;
  }
  final targets = <String, List<SubscriptionNode>>{};
  var uniqueNodes = 0;
  for (final controller in providers.all) {
    if (providerKey != null && controller.storageKey != providerKey) continue;
    if (controller.isExpired) continue;
    final nodes = controller.nodes;
    if (nodes.isEmpty) continue;
    targets[controller.storageKey] = nodes;
    final seen = <String>{};
    for (final node in nodes) {
      if (seen.add(ServerHealthKey.of(node))) uniqueNodes++;
    }
  }
  if (targets.isEmpty) {
    if (refreshCompleted && canShowNotice()) {
      AppNoticeHost.show(
        context,
        AppNoticeData(message: l10n.providersRefreshDone),
      );
    }
    return;
  }
  Timer? slowTimer;
  if (showNotice && !quiet) {
    if (canShowNotice()) {
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message: l10n.serverHealthCheckingShort,
          tone: AppNoticeTone.info,
          icon: Icons.fact_check_outlined,
        ),
      );
    }
  } else if (showNotice && refreshCompleted) {
    // Для коротких списков проверка укладывается в задержку — видна одна пилюля.
    // Для больших и медленных списков показываем спокойный прогресс.
    slowTimer = Timer(ServerConstants.slowHealthNoticeDelay, () {
      if (!context.mounted || !canShowNotice()) return;
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message: l10n.serverHealthCheckingCount(uniqueNodes),
          tone: AppNoticeTone.info,
          icon: Icons.fact_check_outlined,
        ),
      );
    });
    _activeSlowNoticeTimer = slowTimer;
  }
  final effectivePriority =
      providerKey != null ? {providerKey} : priorityOwners;
  try {
    await health.checkAll(
      targets,
      priorityOwners: effectivePriority,
      reuseIfFreshWithin: reuseIfFreshWithin,
    );
  } finally {
    slowTimer?.cancel();
    if (identical(_activeSlowNoticeTimer, slowTimer)) {
      _activeSlowNoticeTimer = null;
    }
  }
  if (!context.mounted || !canShowNotice()) return;

  var reachable = 0;
  var unreachable = 0;
  var unsupported = 0;
  var incomplete = false;
  for (final entry in targets.entries) {
    final report = health.reportFor(entry.key);
    if (report == null) {
      incomplete = true;
      continue;
    }
    final seen = <String>{};
    for (final node in entry.value) {
      if (!seen.add(ServerHealthKey.of(node))) continue;
      final result = report.resultFor(node);
      if (result == null) {
        incomplete = true;
        continue;
      }
      switch (result.state) {
        case ServerHealthState.reachable:
          reachable++;
        case ServerHealthState.unreachable:
          unreachable++;
        case ServerHealthState.unsupported:
          unsupported++;
        case ServerHealthState.checking:
          incomplete = true;
      }
    }
  }
  if (incomplete) return;
  if (refreshCompleted) {
    final checkable = reachable + unreachable;
    if (checkable == 0) {
      AppNoticeHost.show(
        context,
        AppNoticeData(message: l10n.providersRefreshDone),
      );
      return;
    }
    final hasUnreachable = unreachable > 0;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.providersRefreshWithHealth(reachable, checkable),
        tone: hasUnreachable ? AppNoticeTone.warning : AppNoticeTone.success,
        icon:
            hasUnreachable ? Icons.warning_amber_rounded : Icons.check_rounded,
      ),
    );
    return;
  }
  final parts = <String>[
    if (reachable > 0) l10n.serverHealthReachable(reachable),
    if (unreachable > 0) l10n.serverHealthUnreachable(unreachable),
    if (unsupported > 0) l10n.serverHealthUnsupported(unsupported),
  ];
  if (parts.isEmpty) return;
  final unsupportedOnly = reachable == 0 && unreachable == 0 && unsupported > 0;
  final hasUnreachable = unreachable > 0;
  // Без detail уведомление встаёт компактной пилюлей в верхнюю шапку.
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: parts.join(' · '),
      tone: unsupportedOnly
          ? AppNoticeTone.info
          : (hasUnreachable ? AppNoticeTone.warning : AppNoticeTone.success),
      icon: unsupportedOnly
          ? Icons.info_outline_rounded
          : (hasUnreachable
              ? Icons.warning_amber_rounded
              : Icons.check_rounded),
    ),
  );
}
