import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/theme/app_colors.dart';
import '../../../design_system/typography/app_typography.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';
import '../widgets/add_rule_dialog.dart';
import '../widgets/split_tunnel_body.dart';

/// Экран управления правилами и режимами раздельного туннелирования.
///
/// Тонкий оркестратор над [SplitTunnelBody]: в простом режиме скрывает
/// сложную кнопку ручного regex/CIDR-диалога, в расширенном — показывает FAB.
class SplitTunnelScreen extends StatelessWidget {
  /// Создаёт экран правил.
  const SplitTunnelScreen({super.key});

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

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor:
            isDark ? AppColors.darkSurface : AppColors.lightSurface,
        elevation: 0,
        centerTitle: true,
        title: Text(
          l10n.splitTitle,
          style: AppTypography.h3.copyWith(color: textPrimary),
        ),
      ),
      floatingActionButton: isAdvanced
          ? FloatingActionButton(
              backgroundColor: AppColors.accentCool,
              foregroundColor: AppColors.darkTextPrimary,
              tooltip: l10n.splitTooltipAddRule,
              onPressed: () => _openManualRuleDialog(context, controller),
              child: const Icon(Icons.add),
            )
          : null,
      body: const SafeArea(child: SplitTunnelBody()),
    );
  }
}
