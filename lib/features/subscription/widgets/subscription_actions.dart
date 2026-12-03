import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../connection/controllers/connection_controller.dart';
import '../controllers/subscription_controller.dart';
import '../models/subscription_error.dart';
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
      SubscriptionError.noKeys => l10n.subErrorNoKeys,
      SubscriptionError.invalidKey => l10n.subErrorInvalidKey,
      SubscriptionError.expired => l10n.subErrorExpired,
      SubscriptionError.outdatedVersion => l10n.subErrorOutdatedVersion,
      SubscriptionError.noNodes => l10n.subErrorNoNodes,
      SubscriptionError.noTcpChannel => l10n.subErrorNoTcpChannel,
      SubscriptionError.signature => l10n.subErrorSignature,
      SubscriptionError.invalid => l10n.subErrorInvalid,
    };

void _toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void _toastError(BuildContext context, SubscriptionController controller) {
  final code = controller.errorCode;
  if (code == null) return;
  _toast(
    context,
    subscriptionErrorMessage(AppLocalizations.of(context)!, code),
  );
}

/// Добавление подписки: шторка со ссылкой, затем загрузка.
///
/// [sessionOnly] оставляет подписку только в памяти (хранилище недоступно).
Future<void> addSubscriptionFlow(
  BuildContext context, {
  bool sessionOnly = false,
}) async {
  final controller = context.read<SubscriptionController>();
  if (controller.isLoading || (!sessionOnly && controller.restoreFailed)) {
    return;
  }
  final url = await showAddSubscriptionSheet(context);
  if (url == null || !context.mounted) return;
  if (sessionOnly) {
    await controller.addForSession(url);
  } else {
    await controller.addFromUrl(url);
  }
  if (context.mounted) _toastError(context, controller);
}

/// Обновление текущей подписки по сохранённой ссылке.
Future<void> refreshSubscriptionFlow(BuildContext context) async {
  final controller = context.read<SubscriptionController>();
  if (controller.isLoading) return;
  await controller.refresh();
  if (context.mounted) _toastError(context, controller);
}

/// Удаление подписки с подтверждением; активный туннель отключается.
Future<void> removeSubscriptionFlow(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.subRemoveTitle),
      content: Text(l10n.subRemoveBody),
      actions: [
        TextButton(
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
  final subscriptions = context.read<SubscriptionController>();
  final connection = context.read<ConnectionController>();
  // Туннель нельзя оставлять привязанным к удалённой подписке.
  if (connection.state.isActive || connection.state.isTransitioning) {
    await connection.disconnect();
  }
  await subscriptions.remove();
  if (context.mounted) _toast(context, l10n.subRemoved);
}
