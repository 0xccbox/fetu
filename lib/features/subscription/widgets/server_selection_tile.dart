import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../models/subscription_node.dart';
import 'server_location.dart';

/// Положение строки в списке: определяет, рисовать ли разделитель под ней.
enum ServerRowPosition {
  /// Первая строка списка.
  first,

  /// Строка в середине списка.
  middle,

  /// Последняя строка списка.
  last,

  /// Единственная строка.
  only;

  /// Радиус подсветки активной строки.
  static const double radius = 18;

  /// Рисовать ли разделитель под строкой.
  bool get hasDivider =>
      this == ServerRowPosition.first || this == ServerRowPosition.middle;

  /// Положение строки [index] в списке из [count] элементов.
  static ServerRowPosition of(int index, int count) {
    if (count <= 1) return ServerRowPosition.only;
    if (index == 0) return ServerRowPosition.first;
    return index == count - 1
        ? ServerRowPosition.last
        : ServerRowPosition.middle;
  }
}

/// Строка сервера: флаг, название и состояние соединения.
///
/// Тап подключает сервер; у активного сервера тап отключает туннель.
/// Строки лежат прямо на фоне экрана без общей карточки: «карточкой»
/// становится только активная или подключаемая строка (мягкая подсветка),
/// остальные разделены тонкой линией. Ни пинга, ни дублирующего города
/// в строке нет — они не нужны для выбора.
class ServerSelectionTile extends StatelessWidget {
  /// Создаёт кликабельную строку или индикатор текущего соединения.
  const ServerSelectionTile({
    super.key,
    required this.node,
    required this.active,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.focusNode,
    this.busy = false,
    this.displayName,
    this.trailing,
    this.position = ServerRowPosition.middle,
  });

  /// Узел из текущей подписки.
  final SubscriptionNode node;

  /// Туннель установлен на этом узле.
  final bool active;

  /// Узел подключается прямо сейчас.
  final bool selected;

  /// Подключает или отключает узел; null при переходном состоянии туннеля.
  final VoidCallback? onTap;

  /// Уточнение справа от названия (например, протокол одноканального узла).
  final String? subtitle;

  /// Опциональный фокус для перехода с панели статуса.
  final FocusNode? focusNode;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Готовое отображаемое имя; null — берётся из узла.
  final String? displayName;

  /// Хвостовой виджет строки (выбор канала, если есть из чего выбирать).
  final Widget? trailing;

  /// Положение строки в списке.
  final ServerRowPosition position;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final connecting = selected && !active;
    final highlighted = active || connecting;
    final name = displayName ?? serverDisplayName(node);
    final detail = subtitle?.trim();
    final fill = active
        ? brand.withOpacity(0.12)
        : connecting
            ? AppColors.statusConnecting.withOpacity(0.10)
            : AppColors.transparent;
    final status = active
        ? l10n.homeServerActiveNoPing
        : connecting
            ? l10n.statusConnecting
            : null;
    final radius = BorderRadius.circular(ServerRowPosition.radius);

    return Semantics(
      selected: active,
      button: onTap != null,
      hint: active ? l10n.homeDisconnect : l10n.nodeConnect,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: fill,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: focusNode,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 8),
                  child: Row(
                    children: [
                      _FlagTile(
                        country: node.country,
                        ringColor: active
                            ? brand
                            : connecting
                                ? AppColors.statusConnecting
                                : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                text: name,
                                children: [
                                  if (detail != null && detail.isNotEmpty)
                                    TextSpan(
                                      text: '  ·  $detail',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (status != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  status,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.caption.copyWith(
                                    color: active
                                        ? brand
                                        : AppColors.statusConnecting,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(width: 8),
                        trailing!,
                      ],
                      // Индикатор только пока идёт подключение или переключение;
                      // у активной строки справа остаётся выбор канала.
                      if (busy || connecting) ...[
                        const SizedBox(width: 10),
                        SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: busy ? brand : AppColors.statusConnecting,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (position.hasDivider && !highlighted)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 70, end: 12),
              child: Divider(
                height: 1,
                thickness: 1,
                color: scheme.onSurface.withOpacity(0.06),
              ),
            )
          else if (position.hasDivider)
            const SizedBox(height: 1),
        ],
      ),
    );
  }
}

/// Плитка с флагом страны; у активного сервера обведена кольцом статуса.
class _FlagTile extends StatelessWidget {
  const _FlagTile({required this.country, required this.ringColor});

  final String? country;
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: scheme.onSurface.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: ringColor?.withOpacity(0.7) ?? AppColors.transparent,
          width: 1.5,
        ),
      ),
      child: Center(child: CountryFlag(country: country, size: 24)),
    );
  }
}
