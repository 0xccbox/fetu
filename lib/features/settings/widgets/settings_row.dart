import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/app_press_scale.dart';
import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Ряд настроек с названием и текущим значением (режимы, переходы).
class SettingsRow extends StatelessWidget {
  /// Создаёт ряд.
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.leading,
    this.autofocus = false,
    this.toggled,
    this.enabled = true,
    this.semanticEnabled,
    this.subtitleColor,
  });

  /// Название настройки.
  final String title;

  /// Подзаголовок/описание.
  final String? subtitle;

  /// Цвет пояснения; null — обычный вторичный цвет темы.
  final Color? subtitleColor;

  /// Хвост ряда (switch, chevron и т.п.).
  final Widget? trailing;

  /// Иконка слева.
  final Widget? leading;

  /// Обработчик тапа (null — ряд не кликабельный).
  final VoidCallback? onTap;

  /// Запрашивать ли фокус сразу при показе экрана (TV/клавиатура).
  final bool autofocus;

  /// Состояние переключателя для screen reader (если строка управляет switch).
  final bool? toggled;

  /// Доступна ли строка для нажатия.
  final bool enabled;

  /// Явное состояние доступности для screen reader (например, при locked).
  final bool? semanticEnabled;

  @override
  Widget build(BuildContext context) {
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    return MergeSemantics(
      child: Semantics(
        button: toggled == null && onTap != null,
        toggled: toggled,
        enabled:
            semanticEnabled ?? (enabled && (onTap != null || toggled != null)),
        child: FocusHighlightBox(
          borderRadius: BorderRadius.circular(12),
          child: AppPressScale(
            enabled: enabled && onTap != null,
            scale: 0.985,
            child: ListTile(
              autofocus: autofocus,
              enabled: enabled,
              onTap: onTap == null
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      onTap!();
                    },
              focusColor: AppColors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: leading,
              // Единая компактная высота всех рядов настроек (с описанием и без).
              minTileHeight: 58,
              title: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                  fontSize: 15,
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: subtitle == null
                  ? null
                  : Text(
                      subtitle!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: subtitleColor ?? textSecondary),
                    ),
              trailing: onTap != null && trailing == null
                  ? Icon(
                      Icons.chevron_right_rounded,
                      color: textSecondary,
                      size: 20,
                    )
                  : trailing,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            ),
          ),
        ),
      ),
    );
  }
}
