import 'package:fetu/design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Раскрывающийся блок настроек с анимированной стрелкой и списком опций.
class SettingsExpandableTile extends StatefulWidget {
  /// Создаёт раскрывающийся блок.
  const SettingsExpandableTile({
    super.key,
    required this.leading,
    required this.title,
    this.subtitle,
    this.initiallyExpanded = false,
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
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: _toggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: _isExpanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeInOutCubic,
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
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeInOutCubic,
          alignment: Alignment.topCenter,
          child: _isExpanded
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: theme.dividerColor.withOpacity(0.3),
                    ),
                    ...widget.children,
                    const SizedBox(height: 6),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
