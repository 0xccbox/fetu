import 'package:fetu/design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Раскрывающийся блок настроек с анимированной стрелкой и списком опций.
class SettingsExpandableTile extends StatefulWidget {
  /// Создаёт раскрывающийся блок.
  const SettingsExpandableTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.initiallyExpanded = false,
    this.autofocus = false,
    required this.children,
  });

  /// Иконка слева в блоке.
  final Widget leading;

  /// Название группы настроек.
  final String title;

  /// Превью текущего выбора (отображается в свёрнутом виде).
  final String? subtitle;

  /// Раскрыт ли блок по умолчанию.
  final bool initiallyExpanded;

  /// Получает ли заголовок фокус при открытии экрана (пульт ТВ, клавиатура).
  final bool autofocus;

  /// Дочерние опции (раскрывающийся контент).
  final List<Widget> children;

  @override
  State<SettingsExpandableTile> createState() => _SettingsExpandableTileState();
}

class _SettingsExpandableTileState extends State<SettingsExpandableTile>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  void _toggle() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: _isExpanded,
          label: widget.subtitle == null
              ? widget.title
              : '${widget.title}. ${widget.subtitle}',
          excludeSemantics: true,
          onTap: _toggle,
          child: FocusHighlightBox(
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              autofocus: widget.autofocus,
              focusColor: AppColors.transparent,
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      widget.leading,
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              style: AppTypography.labelLarge.copyWith(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (widget.subtitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                widget.subtitle!,
                                style: AppTypography.caption.copyWith(
                                  color: textSecondary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: _isExpanded ? 0.5 : 0.0,
                        duration: AppMotion.resolve(context, AppMotion.medium),
                        curve: AppMotion.emphasizedCurve,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: textSecondary,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        AppCollapse(
          expanded: _isExpanded,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.10),
              ),
              ...widget.children,
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }
}
