import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/core/storage/data_disclosure_preferences.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import 'subscription_url_form.dart';

/// Открывает нижнюю шторку добавления подписки и возвращает URL.
///
/// Шторка прижата к низу экрана: ссылку обычно вставляют, а не набирают.
Future<String?> showAddSubscriptionSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const SensitiveContent(child: AddSubscriptionSheet()),
    );

/// Содержимое шторки: ссылка вставляется кнопкой «Вставить из буфера», затем «Загрузить».
///
/// Буфер обмена сам не читается: на Android 13+ это показывает системное
/// уведомление поверх шторки. Чистая форма: возвращает URL через
/// [Navigator.pop]; загрузка и парсинг остаются в контроллере.
class AddSubscriptionSheet extends StatelessWidget {
  /// Создаёт шторку.
  const AddSubscriptionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.subDialogAddTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.subDialogHint,
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          SubscriptionUrlForm(
            onSubmit: (url) async {
              final confirmed = await confirmDataDisclosure(
                context,
                DataDisclosure.subscription,
              );
              if (confirmed && context.mounted) {
                Navigator.of(context).pop<String>(url);
              }
              return null;
            },
            onSentToTv: () {
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}
