import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/core/constants/server_constants.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../connection/controllers/connection_controller.dart';
import '../controllers/providers_controller.dart';
import '../controllers/subscription_controller.dart';
import '../models/share_models.dart';
import '../models/subscription_error.dart';
import '../models/subscription_node.dart';
import '../services/node_lookup.dart';
import '../services/subscription_url_policy.dart';
import 'add_subscription_sheet.dart';

/// Локализованное сообщение об ошибке подписки.
String subscriptionErrorMessage(
  AppLocalizations l10n,
  SubscriptionError code,
) =>
    switch (code) {
      SubscriptionError.enterUrl => l10n.subErrorEnterUrl,
      SubscriptionError.noUpdateUrl => l10n.subErrorNoUpdateUrl,
      SubscriptionError.network => l10n.subErrorNetwork,
      SubscriptionError.serverError => l10n.subErrorServerError,
      SubscriptionError.accessDenied => l10n.subErrorAccessDenied,
      SubscriptionError.notFound => l10n.subErrorNotFound,
      SubscriptionError.loadFailed => l10n.subErrorLoadFailed,
      SubscriptionError.broken => l10n.subErrorBroken,
      SubscriptionError.saveFailed => l10n.subErrorSaveFailed,
      SubscriptionError.invalidKey => l10n.subErrorInvalidKey,
      SubscriptionError.expired => l10n.subErrorExpired,
      SubscriptionError.outdatedVersion => l10n.subErrorOutdatedVersion,
      SubscriptionError.noNodes => l10n.subErrorNoNodes,
      SubscriptionError.signature => l10n.subErrorSignature,
      SubscriptionError.invalid => l10n.subErrorInvalid,
      SubscriptionError.limitReached => l10n.subErrorLimitReached,
    };

void _toast(
  BuildContext context,
  String message, {
  AppNoticeTone tone = AppNoticeTone.success,
}) {
  AppNoticeHost.show(
    context,
    AppNoticeData(message: message, tone: tone),
  );
}

/// Сбрасывает повреждённое защищённое хранилище после подтверждения.
Future<void> resetProtectedStorageFlow(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final errorColor = Theme.of(context).colorScheme.error;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.subProtectedResetTitle),
      content: Text(l10n.subProtectedResetBody),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.actionCancel),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: errorColor),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.subProtectedResetConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final ok = await context.read<ProvidersController>().resetProtectedStorage();
  if (!context.mounted) return;
  _toast(
    context,
    ok ? l10n.subProtectedResetDone : l10n.subProtectedResetFailed,
    tone: ok ? AppNoticeTone.success : AppNoticeTone.error,
  );
}

void _toastError(BuildContext context, SubscriptionController controller) {
  final code = controller.errorCode;
  if (code == null) return;
  _toast(
    context,
    subscriptionErrorMessage(AppLocalizations.of(context)!, code),
    tone: AppNoticeTone.error,
  );
}

/// Обрабатывает форму и возвращает сообщение ошибки, если нужно его показать.
Future<String?> submitSubscriptionUrlFlow(
  BuildContext context,
  String url, {
  bool sessionOnly = false,
}) async =>
    (await submitSubscriptionUrl(context, url, sessionOnly: sessionOnly)).error;

/// Загружает подписку после подтверждения передачи данных.
/// [sessionOnly] оставляет её в памяти, если обычное хранилище недоступно.
Future<({bool submitted, String? error})> submitSubscriptionUrl(
  BuildContext context,
  String url, {
  bool sessionOnly = false,
}) async {
  final providers = context.read<ProvidersController>();
  final controller = providers.primary;
  final l10n = AppLocalizations.of(context)!;
  bool isBusy() =>
      providers.isLoading || (!sessionOnly && controller.restoreFailed);
  if (!providers.isInitialized || !providers.primary.isInitialized) {
    try {
      await providers.ready.timeout(ServerConstants.readyWaitOnSubmit);
    } catch (_) {}
    if (!context.mounted) return (submitted: false, error: null);
  }
  if (isBusy()) {
    return (
      submitted: false,
      error:
          providers.isLoading ? l10n.subStillLoading : l10n.homeRestoreFailed,
    );
  }
  if (!await confirmSubscriptionDataDisclosure(context) || !context.mounted) {
    return (submitted: false, error: null);
  }
  if (isBusy()) {
    return (
      submitted: false,
      error:
          providers.isLoading ? l10n.subStillLoading : l10n.homeRestoreFailed,
    );
  }
  final SubscriptionError? code;
  if (sessionOnly) {
    await controller.addForSession(url);
    code = controller.errorCode;
  } else {
    code = await providers.addFromUrl(url);
  }
  return (
    submitted: true,
    error: code == null ? null : subscriptionErrorMessage(l10n, code)
  );
}

/// Добавление подписки: шторка со ссылкой, затем загрузка.
///
/// Первая подписка занимает основной слот, следующие добавляются как
/// отдельные провайдеры со своими серверами и ссылками. [sessionOnly]
/// оставляет подписку только в памяти (хранилище недоступно).
Future<void> addSubscriptionFlow(
  BuildContext context, {
  bool sessionOnly = false,
}) async {
  final providers = context.read<ProvidersController>();
  final controller = providers.primary;
  if (providers.isLoading) {
    final l10n = AppLocalizations.of(context)!;
    _toast(context, l10n.subStillLoading, tone: AppNoticeTone.info);
    return;
  }
  if (!sessionOnly && controller.restoreFailed) {
    final l10n = AppLocalizations.of(context)!;
    _toast(context, l10n.homeRestoreFailed, tone: AppNoticeTone.warning);
    return;
  }
  final url = await showAddSubscriptionSheet(context);
  if (url == null || !context.mounted) return;
  final message = await submitSubscriptionUrlFlow(
    context,
    url,
    sessionOnly: sessionOnly,
  );
  if (context.mounted && message != null) {
    _toast(context, message, tone: AppNoticeTone.error);
  }
}

/// Подтверждает передачу данных до загрузки или обновления подписки.
Future<bool> confirmSubscriptionDataDisclosure(BuildContext context) =>
    confirmDataDisclosure(context, DataDisclosure.subscription);

/// Всегда спрашивает явное подтверждение перед загрузкой пакета подписок с
/// другого устройства, показывая источник и предупреждение о похожих доменах.
Future<bool> confirmIncomingSubscriptionBatch(
  BuildContext context, {
  required String sourceLabel,
  required List<ShareItemPayload> items,
}) {
  final l10n = AppLocalizations.of(context)!;
  final origins = <String>{};
  var hasLookalike = false;
  for (final item in items) {
    final uri = SubscriptionUrlPolicy.parse(item.url, allowHttpInDebug: false);
    if (uri != null) {
      origins.add(uri.origin);
      if (SubscriptionUrlPolicy.isLookalikeHost(uri.host)) {
        hasLookalike = true;
      }
    }
  }
  final scheme = Theme.of(context).colorScheme;
  return confirmDataDisclosure(
    context,
    DataDisclosure.subscription,
    title: l10n.subShareConfirmBatchTitle,
    confirmLabel: l10n.subImportLinkConfirm,
    details: [
      Text(l10n.subShareConfirmBatchBody(sourceLabel, items.length)),
      if (origins.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          origins.join('\n'),
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      ],
      if (hasLookalike) ...[
        const SizedBox(height: 10),
        Text(
          l10n.subShareLookalikeShort,
          style: TextStyle(color: scheme.error),
        ),
      ],
    ],
  );
}

/// Обновление текущей или выбранной подписки по сохранённой ссылке.
Future<void> refreshSubscriptionFlow(
  BuildContext context, {
  SubscriptionController? target,
  bool showError = true,
}) async {
  final controller = target ?? context.read<SubscriptionController>();
  if (controller.isLoading ||
      !await confirmSubscriptionDataDisclosure(context) ||
      !context.mounted ||
      controller.isLoading) {
    return;
  }
  await controller.refresh();
  if (showError && context.mounted) _toastError(context, controller);
}

/// Удаление провайдера с подтверждением; туннель через него отключается.
///
/// [target] — удаляемый провайдер; null — основная подписка.
Future<void> removeSubscriptionFlow(
  BuildContext context, {
  SubscriptionController? target,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.subRemoveTitle),
      content: Text(l10n.subRemoveBody),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.subRemoveConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final providers = context.read<ProvidersController>();
  final connection = context.read<ConnectionController>();
  final provider = target ?? providers.primary;
  // Туннель нельзя оставлять привязанным к удалённой подписке; соединение
  // через другого провайдера не трогаем.
  final origin = connection.currentNodeOrigin;
  final ownsTunnel = origin is SubscriptionNode &&
      NodeLookup.indexOf(provider.nodes, origin) >= 0;
  final orphanActive =
      connection.state.isActive && origin == null && providers.all.length <= 1;
  if (connection.state.isTransitioning ||
      (connection.state.isActive && (ownsTunnel || orphanActive))) {
    if (!await connection.disconnectFromUser()) return;
  }
  await providers.remove(provider);
  final hasRemainingServers = providers.all.any(
    (c) => !c.isExpired && c.nodes.isNotEmpty,
  );
  if (!hasRemainingServers &&
      !connection.state.isActive &&
      !connection.state.isTransitioning) {
    connection.clearError();
  }
  if (context.mounted) _toast(context, l10n.subRemoved);
}
