import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../services/subscription_url_policy.dart';

/// Спрашивает, добавить ли подписку по ссылке с сайта; показывает, откуда она.
///
/// Без подтверждения ничего не загружается: ссылку мог прислать кто угодно.
Future<bool> showSubscriptionImportDialog(
  BuildContext context, {
  required String url,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final uri = SubscriptionUrlPolicy.parse(url, allowHttpInDebug: false);
  if (uri == null) return false;
  return confirmDataDisclosure(
    context,
    DataDisclosure.subscription,
    title: l10n.subImportLinkTitle,
    confirmLabel: l10n.subImportLinkConfirm,
    details: [
      Text(l10n.subImportLinkBody(uri.origin)),
      // Гомографы (кириллица вместо латиницы, punycode) — типовой фишинг.
      if (SubscriptionUrlPolicy.isLookalikeHost(uri.host)) ...[
        const SizedBox(height: 12),
        Text(
          l10n.subImportLinkLookalikeWarning,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ],
    ],
  );
}
