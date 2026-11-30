import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';
import 'add_rule_dialog.dart';
import 'split_tunnel_body.dart';

/// Открывает полноразмерную нижнюю шторку управления сплит-туннелем.
Future<void> showSplitTunnelSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const SplitTunnelSheet(),
  );
}

/// Шторка раздельного туннелирования (тонкий оркестратор над [SplitTunnelBody]).
class SplitTunnelSheet extends StatelessWidget {
  /// Создаёт шторку сплит-туннеля.
  const SplitTunnelSheet({super.key});

  Future<void> _openManualRuleDialog(
    BuildContext context,
    SplitTunnelController controller,
  ) async {
    final result = await showDialog<RuleFormResult>(
      context: context,
      builder: (_) => const AddRuleDialog(),
    );
    if (result == null) return;

    final (type, pattern, action) = result;
    await controller.addRule(type: type, pattern: pattern, action: action);
    if (!context.mounted) return;
    final code = controller.errorCode;
    if (code != null) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code),
            ),
          ),
        );
    }
  }

  bool _isAdvanced(BuildContext context) {
    try {
      return context.watch<SettingsController>().mode ==
          UiExperienceMode.advanced;
    } on ProviderNotFoundException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = context.read<SplitTunnelController>();
    final isAdvanced = _isAdvanced(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.splitTitle,
                      style: AppTypography.h3.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isAdvanced)
                    IconButton(
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.accentWarm,
                      ),
                      tooltip: l10n.splitTooltipAddRule,
                      onPressed: () =>
                          _openManualRuleDialog(context, controller),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SplitTunnelBody(
                scrollController: scrollController,
                bottomPadding: 32,
              ),
            ),
          ],
        );
      },
    );
  }
}
