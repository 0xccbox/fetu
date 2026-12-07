import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Спрашивает, добавить ли подписку по ссылке с сайта; показывает, откуда она.
///
/// Без подтверждения ничего не загружается: ссылку мог прислать кто угодно.
Future<bool> showSubscriptionImportDialog(
  BuildContext context, {
  required String url,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final host = Uri.tryParse(url)?.host ?? url;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.subImportLinkTitle),
      content: Text(l10n.subImportLinkBody(host)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.subImportLinkConfirm),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
