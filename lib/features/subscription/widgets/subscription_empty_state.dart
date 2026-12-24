import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import 'subscription_url_form.dart';

/// Пустое состояние экрана подписки (нет данных, ошибка или истёк срок).
class SubscriptionEmptyState extends StatelessWidget {
  /// Создаёт пустое состояние.
  const SubscriptionEmptyState({
    super.key,
    required this.expired,
    required this.restoreFailed,
    required this.onAction,
    this.loading = false,
    this.onSessionImport,
    this.onResetProtectedStorage,
    this.onSubmitUrl,
  });

  /// Подписка истекла.
  final bool expired;

  /// Ошибка расшифровки или восстановления из хранилища.
  final bool restoreFailed;

  /// Действие главной кнопки (повторить / добавить).
  final VoidCallback? onAction;

  /// Идёт ли загрузка.
  final bool loading;

  /// Импорт только на текущую сессию при сбое хранилища.
  final VoidCallback? onSessionImport;

  /// Сброс повреждённого защищённого хранилища.
  final VoidCallback? onResetProtectedStorage;

  /// Прямой ввод URL подписки.
  final Future<String?> Function(String url)? onSubmitUrl;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final inline = !expired && !restoreFailed && onSubmitUrl != null;
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 64,
                color: context.palette.textSecondary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                restoreFailed
                    ? l10n.homeRestoreFailed
                    : expired
                        ? l10n.subErrorExpired
                        : l10n.subEmptyTitle,
                textAlign: TextAlign.center,
                style: AppTypography.h4.copyWith(
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                restoreFailed
                    ? l10n.homeRestoreHint
                    : expired
                        ? l10n.homeRenewHint
                        : (inline ? l10n.subDialogHint : l10n.subEmptyHint),
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: context.palette.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              if (inline)
                SubscriptionUrlForm(enabled: !loading, onSubmit: onSubmitUrl!)
              else
                FilledButton.icon(
                  autofocus: true,
                  onPressed: onAction,
                  icon: Icon(restoreFailed ? Icons.refresh : Icons.add_link),
                  label:
                      Text(restoreFailed ? l10n.homeRetry : l10n.subAddButton),
                ),
              if (onSessionImport != null)
                TextButton(
                  onPressed: onSessionImport,
                  child: Text(l10n.homeUseForSession),
                ),
              if (onResetProtectedStorage != null)
                TextButton(
                  onPressed: onResetProtectedStorage,
                  child: Text(l10n.subProtectedResetAction),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
