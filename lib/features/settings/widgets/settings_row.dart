import 'package:flutter/material.dart';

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
  });

  /// Название настройки.
  final String title;

  /// Подзаголовок/описание.
  final String? subtitle;

  /// Хвост ряда (switch, chevron и т.п.).
  final Widget? trailing;

  /// Иконка слева.
  final Widget? leading;

  /// Обработчик тапа (null — ряд не кликабельный).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    return Semantics(
      button: onTap != null,
      label: title,
      child: ListTile(
        onTap: onTap,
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
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(color: textSecondary),
              ),
        trailing: onTap != null && trailing == null
            ? Icon(
                Icons.chevron_right_rounded,
                color: textSecondary,
                size: 20,
              )
            : trailing,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      ),
    );
  }
}
