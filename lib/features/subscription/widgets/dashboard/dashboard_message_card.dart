import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_content.dart';
import '../../models/cabinet_metric.dart';
import 'cabinet_ui_support.dart';

/// Сообщение провайдера в профиле (заменяет прежний баннер объявлений).
class DashboardMessageCard extends StatelessWidget {
  /// Создаёт карточку сообщения.
  const DashboardMessageCard({
    super.key,
    required this.message,
    required this.onDismiss,
    required this.onAction,
  });

  /// Сообщение.
  final CabinetMessage message;

  /// Скрытие (только для `dismissible`).
  final VoidCallback onDismiss;

  /// Нажатие на кнопку-ссылку сообщения.
  final ValueChanged<String> onAction;

  IconData get _icon => switch (message.tone) {
        CabinetTone.warning => Icons.warning_amber_outlined,
        CabinetTone.danger => Icons.error_outline,
        CabinetTone.success => Icons.check_circle_outline,
        _ => Icons.campaign_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = cabinetToneColor(
      context,
      message.tone == CabinetTone.neutral ? CabinetTone.info : message.tone,
    );
    final title = context.cabinetText(message.title);
    final text = context.cabinetText(message.text);
    final action = message.action;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, color: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty)
                  Text(
                    title,
                    style: AppTypography.labelMedium.copyWith(color: accent),
                  ),
                if (text.isNotEmpty) ...[
                  if (title.isNotEmpty) const SizedBox(height: 4),
                  Text(
                    text,
                    style: AppTypography.bodySmall.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                ],
                if (action != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    onPressed: () => onAction(action.url),
                    child: Text(
                      '${context.cabinetText(action.label)} →',
                      style: AppTypography.labelSmall.copyWith(color: accent),
                    ),
                  ),
              ],
            ),
          ),
          if (message.dismissible)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: l10n.subTooltipHideAnnouncement,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}
