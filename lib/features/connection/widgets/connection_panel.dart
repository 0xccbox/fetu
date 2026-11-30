import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../subscription/widgets/server_location.dart';
import 'connection_button.dart';
import 'connection_status_widget.dart';

/// Полная панель V4: имя сервера, кнопка и метрики сессии.
///
/// Каркас одинаков во всех состояниях: меняется только содержимое, поэтому
/// блоки не «прыгают» при выборе сервера и подключении.
class ConnectionPanel extends StatelessWidget {
  /// Создаёт панель из состояния экрана, без доступа к сетевым операциям.
  const ConnectionPanel({
    super.key,
    required this.nodeName,
    this.nodeCountry,
    required this.hasServers,
    required this.expired,
    required this.restoreFailed,
    this.alignTop = false,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    this.onManageSubscription,
    this.links,
  });

  /// Имя выбранного или активного узла (для скринридеров).
  final String? nodeName;

  /// Код страны узла: над кнопкой показывается только флаг.
  final String? nodeCountry;

  /// Доступен хотя бы один сервер из подписки.
  final bool hasServers;

  /// Сохранённая подписка истекла.
  final bool expired;

  /// Чтение сохранённой записи не удалось, и его можно повторить.
  final bool restoreFailed;

  /// Размещать содержимое сверху, если полноразмерная панель выше окна.
  final bool alignTop;

  /// Локализованное действие основной кнопки.
  final String actionLabel;

  /// Иконка основного действия.
  final IconData actionIcon;

  /// Добавить подписку, выбрать узел или переключить VPN.
  final VoidCallback? onAction;

  /// Открыть экран подписки при её отсутствии или истечении.
  final VoidCallback? onManageSubscription;

  /// Чипы ссылок провайдера под метриками; null, если ссылок нет.
  final Widget? links;

  /// Высота строки сервера: резервирует место, пока сервер не выбран.
  static const _nameSlotHeight = 56.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Сообщение показываем только при проблеме подписки, иначе строка пуста.
    final notice = nodeName ??
        (hasServers
            ? null
            : expired
                ? l10n.subErrorExpired
                : restoreFailed
                    ? l10n.homeRestoreFailed
                    : null);
    final isIssue = nodeName == null && notice != null;
    return Align(
      alignment: alignTop ? Alignment.topCenter : Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: alignTop
              ? const EdgeInsets.fromLTRB(20, 10, 20, 10)
              : const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _nameSlotHeight),
                child: Center(
                  child: nodeName != null
                      ? Semantics(
                          label: nodeName,
                          child: CountryFlag(country: nodeCountry, size: 44),
                        )
                      : notice == null
                          ? null
                          : Semantics(
                              header: true,
                              child: Text(
                                notice,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.h2.copyWith(
                                  color:
                                      isIssue ? theme.colorScheme.error : null,
                                ),
                              ),
                            ),
                ),
              ),
              SizedBox(height: alignTop ? 12 : 20),
              ConnectionButton(
                label: actionLabel,
                icon: actionIcon,
                onPressed: onAction,
              ),
              SizedBox(height: alignTop ? 12 : 20),
              const ConnectionStatusWidget(),
              if (links != null) ...[const SizedBox(height: 8), links!],
              if (onManageSubscription != null &&
                  !hasServers &&
                  (expired || restoreFailed)) ...[
                const SizedBox(height: 12),
                Tooltip(
                  message: l10n.homeTooltipSubscription,
                  excludeFromSemantics: true,
                  child: OutlinedButton.icon(
                    onPressed: onManageSubscription,
                    icon: const Icon(Icons.card_membership_outlined, size: 18),
                    label: Text(l10n.homeTooltipSubscription),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
