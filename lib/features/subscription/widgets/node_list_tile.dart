import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/layout/app_breakpoints.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../models/provider_cabinet.dart';
import '../models/subscription_node.dart';

/// Элемент списка узлов подписки: имя, бейджи, протоколы, подключение.
class NodeListTile extends StatelessWidget {
  /// Создаёт элемент узла.
  const NodeListTile({
    super.key,
    required this.node,
    required this.badges,
    required this.onConnect,
    this.actionLabel,
    this.isSelected = false,
  });

  /// Узел подписки.
  final SubscriptionNode node;

  /// Каталог бейджей (id → метка).
  final Map<String, NodeBadge> badges;

  /// Обработчик подключения.
  final VoidCallback? onConnect;

  /// Подпись действия, если плитка используется для выбора сервера.
  final String? actionLabel;

  /// Отмечает выбранный сервер.
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final badgeLabels = node.badges;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = AppBreakpoints.isCompact(screenWidth) || textScale >= 1.4;

    final titleText = Text(
      node.name.isEmpty ? node.id : node.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.labelLarge.copyWith(color: textPrimary),
    );

    final connectButton = FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
      ),
      onPressed: onConnect,
      icon: Icon(
        isSelected ? Icons.check_circle : Icons.power_settings_new,
        size: 18,
      ),
      label: Text(
        actionLabel ?? l10n.nodeConnect,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    return Card(
      color: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: context.palette.border,
        ),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (stacked) ...[
              titleText,
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: connectButton,
              ),
            ] else
              LayoutBuilder(
                builder: (context, constraints) {
                  final maxButtonWidth =
                      (constraints.maxWidth * 0.54).clamp(96.0, 220.0);
                  return Row(
                    children: [
                      Expanded(child: titleText),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxButtonWidth),
                        child: connectButton,
                      ),
                    ],
                  );
                },
              ),
            if (badgeLabels.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final badgeId in badgeLabels)
                    _badgeChip(context, badgeId),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              node.protocols
                  .map((p) => p.protocolType?.displayName ?? p.type)
                  .join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoSmall.copyWith(color: textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeChip(BuildContext context, String badgeId) {
    final badge = badges[badgeId];
    final label = badge?.label ?? badgeId;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: brand.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AppTypography.labelSmall.copyWith(color: brand),
      ),
    );
  }
}
