import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Минималистичная кнопка-капсула для карточки ошибки.
///
/// Повторяет вид ссылок провайдера («Сайт», «Бот») и бейджа «Авто ▾»:
/// тонкая капсула с прозрачным оверлеем и зоной нажатия не ниже 48 dp.
class ConnectionErrorActionPill extends StatefulWidget {
  /// Создаёт капсулу действия карточки ошибки.
  const ConnectionErrorActionPill({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.semanticLabel,
    this.primary = false,
    this.busy = false,
    this.expand = false,
  });

  /// Подпись на капсуле.
  final String label;

  /// Обработчик нажатия (`null` — кнопка недоступна).
  final VoidCallback? onPressed;

  /// Иконка слева от подписи.
  final IconData? icon;

  /// Иконка справа от подписи (например, стрелка меню «Ещё ▾»).
  final IconData? trailingIcon;

  /// Явная озвучка для экранного диктора.
  final String? semanticLabel;

  /// Главное ли это действие (чуть более выразительная заливка и контур).
  final bool primary;

  /// Показывать ли индикатор выполнения вместо [icon].
  final bool busy;

  /// Растягивать ли капсулу на всю ширину родителя (для пары равных кнопок).
  final bool expand;

  /// Горизонтальный внутренний отступ капсулы (общий с расчётом высоты).
  static const double hPad = 12;

  /// Вертикальный внутренний отступ капсулы (общий с расчётом высоты).
  static const double vPad = 7;

  /// Размер левой иконки.
  static const double iconSize = 15;

  /// Зазор между левой иконкой и текстом.
  static const double iconGap = 6;

  /// Размер правой стрелки.
  static const double chevronSize = 15;

  /// Зазор между текстом и правой стрелкой.
  static const double chevronGap = 3;

  /// Минимальная высота зоны нажатия (требование доступности).
  static const double touchHeight = 48;

  /// Стиль подписи капсулы (общий для отрисовки и измерения ширины).
  static TextStyle textStyle() => AppTypography.labelMedium.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.15,
      );

  @override
  State<ConnectionErrorActionPill> createState() =>
      _ConnectionErrorActionPillState();
}

class _ConnectionErrorActionPillState extends State<ConnectionErrorActionPill> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  void didUpdateWidget(covariant ConnectionErrorActionPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null) {
      _pressed = false;
      _hovered = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final enabled = widget.onPressed != null;
    final pressed = enabled && _pressed;
    final hovered = enabled && _hovered;

    final fill = widget.primary
        ? (isDark
            ? scheme.onSurface.withValues(
                alpha: pressed
                    ? 0.22
                    : hovered
                        ? 0.19
                        : 0.15,
              )
            : (pressed
                ? Color.alphaBlend(
                    scheme.onSurface.withValues(alpha: 0.08),
                    scheme.surface,
                  )
                : scheme.surface))
        : scheme.onSurface.withValues(
            alpha: pressed
                ? 0.10
                : hovered
                    ? 0.06
                    : (isDark ? 0.04 : 0.0),
          );
    final foreground =
        widget.primary ? scheme.onSurface : scheme.onSurfaceVariant;
    final border = widget.primary
        ? BorderSide(
            color: scheme.onSurface.withValues(alpha: isDark ? 0.24 : 0.16),
            width: 0.9,
          )
        : BorderSide(
            color: scheme.onSurface.withValues(alpha: isDark ? 0.16 : 0.14),
            width: 0.8,
          );
    final shadows = widget.primary && !isDark
        ? [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.06),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ]
        : null;

    final leading = widget.busy
        ? SizedBox.square(
            dimension: 13,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: foreground,
            ),
          )
        : widget.icon == null
            ? null
            : Icon(
                widget.icon,
                size: ConnectionErrorActionPill.iconSize,
                color: foreground,
              );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel ?? widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.48,
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(24),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              customBorder: const StadiumBorder(),
              overlayColor: const WidgetStatePropertyAll(AppColors.transparent),
              focusColor: AppColors.transparent,
              hoverColor: AppColors.transparent,
              splashColor: AppColors.transparent,
              highlightColor: AppColors.transparent,
              onHighlightChanged: (value) {
                if (mounted && _pressed != value) {
                  setState(() => _pressed = value);
                }
              },
              onHover: (value) {
                if (mounted && _hovered != value) {
                  setState(() => _hovered = value);
                }
              },
              onTap: widget.onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: ConnectionErrorActionPill.touchHeight,
                ),
                child: Center(
                  widthFactor: widget.expand ? null : 1,
                  child: AnimatedScale(
                    scale: pressed &&
                            MediaQuery.maybeDisableAnimationsOf(context) != true
                        ? 0.96
                        : 1.0,
                    duration: AppMotion.resolve(context, AppMotion.fast),
                    curve: AppMotion.emphasizedCurve,
                    child: AnimatedContainer(
                      duration: AppMotion.resolve(context, AppMotion.fast),
                      curve: AppMotion.standardCurve,
                      width: widget.expand ? double.infinity : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: ConnectionErrorActionPill.hPad,
                        vertical: ConnectionErrorActionPill.vPad,
                      ),
                      decoration: ShapeDecoration(
                        color: fill,
                        shadows: shadows,
                        shape: StadiumBorder(side: border),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (leading != null) ...[
                              leading,
                              const SizedBox(
                                width: ConnectionErrorActionPill.iconGap,
                              ),
                            ],
                            Text(
                              widget.label,
                              maxLines: 1,
                              softWrap: false,
                              style: ConnectionErrorActionPill.textStyle()
                                  .copyWith(
                                color: foreground,
                                fontWeight: widget.primary
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            if (widget.trailingIcon != null) ...[
                              const SizedBox(
                                width: ConnectionErrorActionPill.chevronGap,
                              ),
                              Icon(
                                widget.trailingIcon,
                                size: ConnectionErrorActionPill.chevronSize,
                                color: foreground,
                              ),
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
        ),
      ),
    );
  }
}
