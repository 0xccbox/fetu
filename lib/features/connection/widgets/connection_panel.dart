import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/services/ux_terminology_translator.dart';
import '../../subscription/widgets/server_location.dart';
import '../controllers/connection_controller.dart';
import 'connection_button.dart';
import 'connection_status_widget.dart';

/// Верхняя панель подключения: дашборд метрик, выбранный узел и круглая кнопка.
class ConnectionPanel extends StatelessWidget {
  /// Создаёт развёрнутую панель главного экрана.
  const ConnectionPanel({
    super.key,
    required this.nodeName,
    this.nodeCountry,
    required this.hasServers,
    required this.expired,
    required this.restoreFailed,
    this.loading = false,
    this.alignTop = false,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  /// Имя выбранного или активного узла.
  final String? nodeName;

  /// Код страны выбранного или активного узла.
  final String? nodeCountry;

  /// Доступен хотя бы один сервер из подписки.
  final bool hasServers;

  /// Сохранённая подписка истекла.
  final bool expired;

  /// Чтение сохранённой записи временно не удалось.
  final bool restoreFailed;

  /// Идёт начальная загрузка подписки.
  final bool loading;

  /// Выравнивать содержимое сверху в ограниченной по высоте шапке.
  final bool alignTop;

  /// Локализованное действие основной кнопки.
  final String actionLabel;

  /// Иконка основного действия.
  final IconData actionIcon;

  /// Обработчик нажатия основной кнопки.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final gap = alignTop ? 8.0 : 12.0;

    return Align(
      alignment: alignTop ? Alignment.topCenter : Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: alignTop
              ? const EdgeInsets.fromLTRB(16, 6, 16, 8)
              : const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ConnectionStatusWidget(),
              if (nodeName != null) ...[
                SizedBox(height: gap),
                Semantics(
                  label: nodeName,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CountryFlag(country: nodeCountry, size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            nodeName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else if (!hasServers && !expired && !restoreFailed) ...[
                SizedBox(height: gap),
                if (loading)
                  LinearProgressIndicator(
                    semanticsLabel: l10n.homeLoadingSubscription,
                  )
                else ...[
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.homeStartTitle,
                      textAlign: TextAlign.center,
                      style: AppTypography.h3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.homeStartHint,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
              SizedBox(height: alignTop ? 10 : 14),
              ConnectionButton(
                label: actionLabel,
                icon: actionIcon,
                nodeName: nodeName,
                onPressed: onAction,
              ),
              const _ConnectionFeedback(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionFeedback extends StatelessWidget {
  const _ConnectionFeedback();

  @override
  Widget build(BuildContext context) {
    final error = context.select((ConnectionController c) => c.errorCode);
    if (error == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(
          UxTerminologyTranslator.connectionErrorLabel(l10n, error),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
