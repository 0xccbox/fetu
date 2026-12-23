import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../servers/controllers/server_health_controller.dart';
import '../../servers/models/server_health.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/models/subscription_node.dart';

/// Запускает проверку доступности серверов и показывает короткий итог.
///
/// [providerKey] — проверить только этого провайдера; null — всех активных
/// провайдеров. Это именно проверка TCP-портов, а не обновление подписки:
/// ссылки, ключи и список серверов не меняются.
Future<void> checkServersAndShowResult(
  BuildContext context, {
  String? providerKey,
}) async {
  final providers = context.read<ProvidersController>();
  final health = context.read<ServerHealthController?>();
  if (health == null) return;
  final targets = <String, List<SubscriptionNode>>{};
  for (final controller in providers.all) {
    if (providerKey != null && controller.storageKey != providerKey) continue;
    if (controller.isExpired) continue;
    final nodes =
        controller.subscription?.selectableNodes ?? const <SubscriptionNode>[];
    if (nodes.isNotEmpty) targets[controller.storageKey] = nodes;
  }
  if (targets.isEmpty) return;
  final l10n = AppLocalizations.of(context)!;
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: l10n.serverHealthCheckingShort,
      tone: AppNoticeTone.info,
      icon: Icons.fact_check_outlined,
    ),
  );
  await health.checkAll(targets);
  if (!context.mounted) return;

  var reachable = 0;
  var unreachable = 0;
  var unsupported = 0;
  var total = 0;
  for (final entry in targets.entries) {
    final report = health.reportFor(entry.key);
    if (report == null) continue;
    for (final node in entry.value) {
      final result = report.resultFor(node);
      if (result == null) continue;
      total++;
      switch (result.state) {
        case ServerHealthState.reachable:
          reachable++;
        case ServerHealthState.unreachable:
          unreachable++;
        case ServerHealthState.unsupported:
          unsupported++;
        case ServerHealthState.checking:
          break;
      }
    }
  }
  if (total == 0) return;
  final summary = l10n.serverHealthNoticeSummary(
    reachable,
    total,
    unreachable,
    unsupported,
  );
  final hasUnreachable = unreachable > 0;
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: l10n.serverHealthNoticeTitle,
      detail: '$summary ${l10n.serverHealthLegendHint}',
      tone: hasUnreachable ? AppNoticeTone.warning : AppNoticeTone.success,
      icon: hasUnreachable
          ? Icons.warning_amber_rounded
          : Icons.fact_check_outlined,
    ),
  );
}
