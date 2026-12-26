import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/app_motion.dart';
import '../theme/app_colors.dart';
import '../typography/app_typography.dart';
import 'anchored_popover.dart';
import 'app_press_scale.dart';
import 'app_switch.dart';
import 'focus_highlight_box.dart';

/// Вид строки мини-окна: определяет правую часть и семантику.
///
/// [option] — радио-вариант, [toggle] — переключатель, [action] — переход или
/// действие со стрелкой, [info] — информационное значение без нажатия.
enum _TileKind { option, toggle, action, info }

/// Строка мини-окна: серая в покое, зелёная, когда выбрана или включена.
///
/// Единый вид для вариантов (радио), переключателей (switch), действий
/// («Подробнее…») и информационных значений. Строки сами подключаются
/// к каскадной анимации [PopoverCascade], если лежат внутри мини-окна.
class PopoverTile extends StatelessWidget {
  const PopoverTile._({
    super.key,
    required _TileKind kind,
    required this.icon,
    required this.title,
    this.hint,
    this.tag,
    this.hintColor,
    this.active = false,
    this.locked = false,
    this.destructive = false,
    this.showChevron = true,
    this.value,
    this.onTap,
    this.cascadeIndex = 0,
    this.autofocus = false,
  }) : _kind = kind;

  /// Вариант выбора (радио): [checked] отмечает текущий, [tag] — «Сейчас работает».
  factory PopoverTile.option({
    Key? key,
    required IconData icon,
    required String title,
    String? hint,
    String? tag,
    required bool checked,
    required VoidCallback? onTap,
    int cascadeIndex = 0,
    bool autofocus = false,
  }) =>
      PopoverTile._(
        key: key,
        kind: _TileKind.option,
        icon: icon,
        title: title,
        hint: hint,
        tag: tag,
        active: checked,
        onTap: onTap,
        cascadeIndex: cascadeIndex,
        autofocus: autofocus,
      );

  /// Переключатель включено/выключено; тап по всей строке меняет значение.
  factory PopoverTile.toggle({
    Key? key,
    required IconData icon,
    required String title,
    String? hint,
    required bool value,
    required ValueChanged<bool>? onChanged,
    bool locked = false,
    int cascadeIndex = 0,
    bool autofocus = false,
  }) =>
      PopoverTile._(
        key: key,
        kind: _TileKind.toggle,
        icon: icon,
        title: title,
        hint: hint,
        active: value,
        locked: locked,
        onTap: (locked || onChanged == null) ? null : () => onChanged(!value),
        cascadeIndex: cascadeIndex,
        autofocus: autofocus,
      );

  /// Действие со стрелкой («Подробнее…»): открывает отдельный экран или шторку.
  factory PopoverTile.action({
    Key? key,
    required IconData icon,
    required String title,
    String? hint,
    required VoidCallback? onTap,
    bool busy = false,
    bool destructive = false,
    bool showChevron = true,
    Color? hintColor,
    int cascadeIndex = 0,
    bool autofocus = false,
  }) =>
      PopoverTile._(
        key: key,
        kind: _TileKind.action,
        icon: icon,
        title: title,
        hint: hint,
        hintColor: hintColor,
        active: busy,
        destructive: destructive,
        showChevron: showChevron,
        onTap: onTap,
        cascadeIndex: cascadeIndex,
        autofocus: autofocus,
      );

  /// Информационная строка с текущим значением справа (без нажатия).
  factory PopoverTile.info({
    Key? key,
    required IconData icon,
    required String title,
    required String value,
    bool highlighted = false,
    int cascadeIndex = 0,
  }) =>
      PopoverTile._(
        key: key,
        kind: _TileKind.info,
        icon: icon,
        title: title,
        value: value,
        active: highlighted,
        cascadeIndex: cascadeIndex,
      );

  final _TileKind _kind;

  /// Иконка в круглом бейдже слева.
  final IconData icon;

  /// Заголовок строки.
  final String title;

  /// Пояснение под заголовком.
  final String? hint;

  /// Короткая зелёная метка рядом с заголовком.
  final String? tag;

  /// Цвет пояснения; null — приглушённый цвет темы (например, для статуса).
  final Color? hintColor;

  /// Выбрана / включена / идёт работа — подсвечивает строку зелёным.
  final bool active;

  /// Переключатель зафиксирован текущим режимом (остаётся ярким с замком).
  final bool locked;

  /// Опасное действие (например, удаление) — подсвечивает значок и заголовок
  /// цветом ошибки.
  final bool destructive;

  /// Показывать ли правую стрелку у действия (выключается для мгновенных
  /// действий вроде обновления или удаления).
  final bool showChevron;

  /// Значение справа для информационных строк.
  final String? value;

  /// Обработчик нажатия (null — строка неактивна).
  final VoidCallback? onTap;

  /// Номер строки для каскадного появления.
  final int cascadeIndex;

  /// Запрашивать ли фокус сразу при открытии мини-окна.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    final enabled = onTap != null || _kind == _TileKind.info;
    final isBusy = _kind == _TileKind.action && active;
    // Переключатели (toggle) уже подсвечивают сам тумблер — не заливаем всю строку зелёным.
    final rowHighlighted =
        active && (_kind == _TileKind.option || _kind == _TileKind.info);
    final isActiveToggle = _kind == _TileKind.toggle && active;
    final badgeHighlighted =
        (rowHighlighted || isBusy || isActiveToggle) && !destructive;

    final tile = Semantics(
      inMutuallyExclusiveGroup: _kind == _TileKind.option,
      checked: _kind == _TileKind.option ? active : null,
      toggled: _kind == _TileKind.toggle ? active : null,
      button: _kind == _TileKind.option || _kind == _TileKind.action,
      enabled: enabled,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.standard),
          curve: AppMotion.standardCurve,
          decoration: BoxDecoration(
            color: rowHighlighted
                ? brand.withValues(alpha: 0.10)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          child: FocusHighlightBox(
            borderRadius: BorderRadius.circular(13),
            child: Material(
              color: AppColors.transparent,
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                autofocus: autofocus,
                focusColor: AppColors.transparent,
                onTap: onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onTap!();
                      },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: PopoverMetrics.tileHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        _Badge(
                          icon: icon,
                          active: badgeHighlighted,
                          destructive: destructive,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _Texts(tile: this, brand: brand)),
                        if (_kind != _TileKind.action ||
                            active ||
                            showChevron) ...[
                          const SizedBox(width: 8),
                          _Trailing(tile: this, brand: brand),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return PopoverCascade(
      index: cascadeIndex,
      child: AppPressScale(
        enabled: onTap != null,
        scale: 0.985,
        child: tile,
      ),
    );
  }
}

/// Круглый значок слева: серый в покое, зелёный у активной строки.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.active,
    this.destructive = false,
  });

  final IconData icon;
  final bool active;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final error = AppColors.errorFor(theme.brightness);
    final bg = destructive
        ? error.withValues(alpha: 0.12)
        : active
            ? brand.withValues(alpha: 0.16)
            : scheme.onSurface.withValues(alpha: 0.06);
    final fg = destructive
        ? error
        : active
            ? brand
            : scheme.onSurfaceVariant;
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.standard),
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: bg,
      ),
      child: Icon(
        icon,
        size: 18,
        color: fg,
      ),
    );
  }
}

/// Заголовок (до двух строк), необязательная зелёная метка и пояснение.
class _Texts extends StatelessWidget {
  const _Texts({required this.tile, required this.brand});

  final PopoverTile tile;
  final Color brand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              tile.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelMedium.copyWith(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: tile.destructive
                    ? AppColors.errorFor(Theme.of(context).brightness)
                    : null,
              ),
            ),
            if (tile.tag != null)
              Text(
                tile.tag!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption.copyWith(
                  color: brand,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        if (tile.hint != null) ...[
          const SizedBox(height: 1),
          Text(
            tile.hint!,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall.copyWith(
              color: tile.hintColor ?? scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Правая часть строки зависит от вида: галочка, переключатель, стрелка/спиннер
/// или значение. Переключатель только показывает состояние — нажатие ловит вся
/// строка, поэтому у него `IgnorePointer` и скрытая семантика.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.tile, required this.brand});

  final PopoverTile tile;
  final Color brand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant.withValues(alpha: 0.5);
    switch (tile._kind) {
      case _TileKind.option:
        return Icon(
          tile.active
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 20,
          color: tile.active ? brand : muted,
        );
      case _TileKind.toggle:
        // Нажатие обрабатывает вся строка, сам переключатель только показывает.
        return ExcludeSemantics(
          child: IgnorePointer(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tile.locked) ...[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                ],
                AppSwitch(
                  value: tile.active,
                  enabled: tile.onTap != null,
                  locked: tile.locked,
                ),
              ],
            ),
          ),
        );
      case _TileKind.action:
        if (tile.active) {
          return SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: brand,
            ),
          );
        }
        if (!tile.showChevron) return const SizedBox.shrink();
        return Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: tile.destructive
              ? AppColors.errorFor(Theme.of(context).brightness)
              : scheme.onSurfaceVariant,
        );
      case _TileKind.info:
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 112),
          child: Text(
            tile.value ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: AppTypography.labelMedium.copyWith(
              fontSize: 13.5,
              color: tile.active ? brand : scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
    }
  }
}
