import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/subscription_node.dart';
import 'server_location.dart';

/// Компактная строка сервера: флаг, название, пинг и состояние.
class ServerSelectionTile extends StatelessWidget {
  /// Создаёт кликабельную карточку или индикатор текущего соединения.
  const ServerSelectionTile({
    super.key,
    required this.node,
    required this.active,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.latencyMs,
    this.focusNode,
    this.busy = false,
    this.displayName,
    this.trailing,
  });

  /// Узел из текущей подписки.
  final SubscriptionNode node;

  /// Туннель установлен на этом узле.
  final bool active;

  /// Узел выбран для будущего подключения.
  final bool selected;

  /// Выбирает узел; null при переходном состоянии туннеля.
  final VoidCallback? onTap;

  /// Дополнительная подпись под названием узла (например, протоколы в Advanced).
  final String? subtitle;

  /// Кэшированная задержка узла (мс), если измерена.
  final int? latencyMs;

  /// Опциональный фокус для перехода с кнопки «Выбрать сервер».
  final FocusNode? focusNode;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Готовое отображаемое имя; null — берётся из узла. Список передаёт
  /// различённые имена при коллизиях одинаковых названий.
  final String? displayName;

  /// Хвостовой виджет карточки (например, меню канала в Advanced-режиме);
  /// заменяет шеврон. null — обычный шеврон.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final highlighted = active || selected;
    final accent = active ? AppColors.statusConnected : scheme.primary;
    final label = active ? l10n.statusConnected : l10n.homeSelectedServer;
    return Semantics(
      selected: highlighted,
      button: onTap != null,
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        color: highlighted
            ? Color.alphaBlend(accent.withOpacity(0.12), scheme.surface)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: highlighted ? accent : theme.dividerColor,
            width: highlighted ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          focusNode: focusNode,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  CountryFlag(country: node.country, size: 30),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName ?? serverDisplayName(node),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (subtitle != null && subtitle!.trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (latencyMs != null) ...[
                    Text(
                      l10n.telemetryLatencyValue(latencyMs!),
                      style: AppTypography.monoSmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  if (trailing != null) ...[
                    trailing!,
                    const SizedBox(width: 4),
                  ],
                  if (busy)
                    SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    )
                  else if (highlighted)
                    Icon(
                      active
                          ? Icons.shield_rounded
                          : Icons.check_circle_rounded,
                      color: accent,
                      semanticLabel: label,
                    )
                  else if (onTap != null && trailing == null)
                    Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
