import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import 'rule_l10n.dart';

/// Карточка-переключатель пакета маршрутизации (провайдера или каталога).
///
/// В простом режиме — понятное название, описание и тумблер.
/// В расширенном режиме — дополнительно показывает статус `.srs` и число зеркал.
class RoutingPackTile extends StatelessWidget {
  /// Создаёт карточку пакета.
  const RoutingPackTile({
    super.key,
    required this.pack,
    required this.enabled,
    required this.effectiveInMode,
    required this.syncStatus,
    required this.showTechnicalDetails,
    required this.onChanged,
  });

  /// Отображаемый пакет.
  final RoutingPack pack;

  /// Включён ли тумблер пакета.
  final bool enabled;

  /// Действует ли пакет в текущем режиме маршрутизации.
  final bool effectiveInMode;

  /// Статус кэша `.srs`.
  final PackSyncStatus syncStatus;

  /// Показывать ли технические детали (Advanced-режим).
  final bool showTechnicalDetails;

  /// Обработчик переключения тумблера.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final title = pack.localizedTitle(l10n);
    final desc = pack.localizedDescription(l10n);
    final accent = pack.action._color;

    return Card(
      color: surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border),
      ),
      child: Opacity(
        opacity: effectiveInMode ? 1.0 : 0.55,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: CircleAvatar(
            radius: 18,
            backgroundColor: accent.withOpacity(0.14),
            child: Icon(pack._icon, size: 20, color: accent),
          ),
          title: Text(
            title,
            style: AppTypography.labelLarge.copyWith(color: textPrimary),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (desc.isNotEmpty)
                Text(
                  desc,
                  style: AppTypography.caption.copyWith(color: textSecondary),
                ),
              if (showTechnicalDetails) ...[
                const SizedBox(height: 4),
                Text(
                  _technicalMeta(l10n),
                  style: AppTypography.caption.copyWith(
                    color: syncStatus == PackSyncStatus.failed
                        ? AppColors.statusError
                        : textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
          trailing: Semantics(
            label: title,
            toggled: enabled,
            child: Switch(
              value: enabled,
              onChanged: effectiveInMode ? onChanged : null,
            ),
          ),
          onTap: effectiveInMode ? () => onChanged(!enabled) : null,
        ),
      ),
    );
  }

  String _technicalMeta(AppLocalizations l10n) {
    final parts = <String>[
      pack.action.label(l10n),
      syncStatus.label(l10n),
      if (pack.ruleSetUrls.length > 1) '${pack.ruleSetUrls.length} mirrors',
      if (pack.inlineRules.isNotEmpty)
        l10n.presetDomainsSuffix(pack.inlineRules.length),
    ];
    return parts.join(' · ');
  }
}

extension _PackUi on RoutingPack {
  IconData get _icon => switch (category) {
        RoutingPackCategory.regionalDirect => Icons.public_rounded,
        RoutingPackCategory.unblockProxy => Icons.vpn_lock_rounded,
        RoutingPackCategory.globalService => Icons.apps_rounded,
        RoutingPackCategory.privacyBlock => Icons.gpp_good_rounded,
      };
}

extension _ActionColor on RuleAction {
  Color get _color => switch (this) {
        RuleAction.proxy => AppColors.accentCool,
        RuleAction.direct => AppColors.statusConnected,
        RuleAction.block => AppColors.statusError,
      };
}
