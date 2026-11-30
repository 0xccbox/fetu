import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/split_tunnel_constants.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/split_rule.dart';
import '../services/regional_pack_catalog.dart';
import '../services/smart_service_catalog.dart';
import 'add_rule_dialog.dart';
import 'quick_site_action_card.dart';
import 'routing_mode_selector.dart';
import 'routing_pack_tile.dart';
import 'rule_l10n.dart';
import 'rule_list_item.dart';

/// Общее содержимое экрана и шторки раздельного туннелирования.
///
/// Адаптируется к [UiExperienceMode]: в простом режиме скрывает технические
/// детали (`regex`, `ip_cidr`, `.srs`-метаданные), оставляя 1-тап режимы,
/// переключатели пакетов и быстрый поиск/проверку сайта.
class SplitTunnelBody extends StatelessWidget {
  /// Создаёт тело интерфейса Split Tunneling.
  const SplitTunnelBody({
    super.key,
    this.scrollController,
    this.bottomPadding = SplitTunnelConstants.rulesListBottomPadding,
  });

  /// Опциональный скролл-контроллер (для `DraggableScrollableSheet`).
  final ScrollController? scrollController;

  /// Нижний отступ списка.
  final double bottomPadding;

  Future<void> _openRuleDialog(
    BuildContext context,
    SplitTunnelController controller, {
    SplitRule? initial,
  }) async {
    final result = await showDialog<RuleFormResult>(
      context: context,
      builder: (_) => AddRuleDialog(initial: initial),
    );
    if (result == null) return;

    final (type, pattern, action) = result;
    if (initial == null) {
      await controller.addRule(type: type, pattern: pattern, action: action);
    } else {
      await controller.updateRule(
        initial.id,
        type: type,
        pattern: pattern,
        action: action,
      );
    }
    if (context.mounted) _showErrorIfAny(context, controller);
  }

  void _showErrorIfAny(
    BuildContext context,
    SplitTunnelController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final code = controller.errorCode;
    if (code == null) return;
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

  void _showAddedSnack(BuildContext context, String target) {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.routingQuickAdded(target))),
      );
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
    final controller = context.watch<SplitTunnelController>();
    final isAdvanced = _isAdvanced(context);
    final activePackIds = {for (final p in controller.activePacks) p.id};
    final catalogPacks =
        RegionalPackCatalog.packsForRegion(controller.regionCode);
    final displayedRules = isAdvanced ? controller.rules : controller.userRules;

    return ListView(
      controller: scrollController,
      padding: EdgeInsets.only(top: 4, bottom: bottomPadding),
      children: [
        if (controller.errorCode != null)
          _ErrorBanner(
            message: UxTerminologyTranslator.splitTunnelErrorLabel(
              l10n,
              controller.errorCode!,
            ),
          ),
        _SectionHeader(l10n.routingSectionMode),
        RoutingModeSelector(
          selected: controller.mode,
          onSelected: (mode) async {
            await controller.setRoutingMode(mode);
            if (context.mounted) _showErrorIfAny(context, controller);
          },
        ),
        if (controller.mode == RoutingMode.smart)
          _RegionPickerTile(
            regionCode: controller.regionCode,
            onChanged: (code) async {
              await controller.setRegionCode(code);
              if (context.mounted) _showErrorIfAny(context, controller);
            },
          ),
        if (controller.providerPacks.isNotEmpty) ...[
          _SectionHeader(l10n.routingSectionProviderPacks),
          for (final pack in controller.providerPacks)
            RoutingPackTile(
              pack: pack,
              enabled: controller.isPackEnabled(pack),
              effectiveInMode: _isPackVisibleAsEffective(pack, controller.mode),
              syncStatus: controller.syncStatusFor(pack),
              showTechnicalDetails: isAdvanced,
              onChanged: (v) async {
                await controller.setPackEnabled(pack.id, v);
                if (context.mounted) _showErrorIfAny(context, controller);
              },
            ),
        ],
        _SectionHeader(l10n.routingSectionPacks),
        for (final pack in catalogPacks)
          RoutingPackTile(
            pack: pack,
            enabled: controller.isPackEnabled(pack),
            effectiveInMode: activePackIds.contains(pack.id) ||
                _isPackVisibleAsEffective(pack, controller.mode),
            syncStatus: controller.syncStatusFor(pack),
            showTechnicalDetails: isAdvanced,
            onChanged: (v) async {
              await controller.setPackEnabled(pack.id, v);
              if (context.mounted) _showErrorIfAny(context, controller);
            },
          ),
        _SectionHeader(l10n.routingSectionSmartOptions),
        _SmartOptionsCard(
          bypassLocalNetwork: controller.bypassLocalNetwork,
          splitDnsEnabled: controller.splitDnsEnabled,
          onBypassLocalChanged: (v) async {
            await controller.setBypassLocalNetwork(v);
            if (context.mounted) _showErrorIfAny(context, controller);
          },
          onSplitDnsChanged: (v) async {
            await controller.setSplitDnsEnabled(v);
            if (context.mounted) _showErrorIfAny(context, controller);
          },
        ),
        _SectionHeader(l10n.routingSectionQuickAdd),
        QuickSiteActionCard(
          onCheckRoute: controller.checkRoute,
          showBlockAction: isAdvanced,
          onAddSite: (input, action) async {
            final ok = await controller.addQuickSite(input, action);
            if (!context.mounted) return ok;
            if (ok) {
              final clean =
                  SmartServiceCatalog.extractCleanDomain(input) ?? input;
              _showAddedSnack(context, clean);
            } else {
              _showErrorIfAny(context, controller);
            }
            return ok;
          },
          onPickCatalogApp: (app, action) async {
            final ok = await controller.applyServiceGroup(app, action);
            if (!context.mounted) return ok;
            if (ok) {
              _showAddedSnack(context, app.name);
            } else {
              _showErrorIfAny(context, controller);
            }
            return ok;
          },
        ),
        _SectionHeader(
          isAdvanced
              ? l10n.routingSectionAdvanced
              : l10n.routingSectionExceptions,
        ),
        if (displayedRules.isEmpty)
          _EmptyRulesHint(message: l10n.routingEmptyExceptions)
        else
          for (final rule in displayedRules)
            RuleListItem(
              rule: rule,
              onTap: () => _openRuleDialog(context, controller, initial: rule),
              onToggle: (value) async {
                await controller.setRuleEnabled(rule.id, value);
                if (context.mounted) _showErrorIfAny(context, controller);
              },
              onDelete: () async {
                await controller.removeRule(rule.id);
                if (context.mounted) _showErrorIfAny(context, controller);
              },
            ),
      ],
    );
  }

  static bool _isPackVisibleAsEffective(RoutingPack pack, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global => pack.action == RuleAction.block,
        RoutingMode.smart => true,
        RoutingMode.selective => pack.action != RuleAction.direct,
      };
}

class _RegionPickerTile extends StatelessWidget {
  const _RegionPickerTile({
    required this.regionCode,
    required this.onChanged,
  });

  final String regionCode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: AppColors.accentWarm),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: regionCode,
                isExpanded: true,
                style: AppTypography.bodyMedium.copyWith(color: textPrimary),
                items: [
                  for (final code in SplitTunnelConstants.supportedRegionCodes)
                    DropdownMenuItem(
                      value: code,
                      child: Text(
                        '${l10n.routingRegionLabel}: ${code.regionLabel(l10n)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onChanged(value);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmartOptionsCard extends StatelessWidget {
  const _SmartOptionsCard({
    required this.bypassLocalNetwork,
    required this.splitDnsEnabled,
    required this.onBypassLocalChanged,
    required this.onSplitDnsChanged,
  });

  final bool bypassLocalNetwork;
  final bool splitDnsEnabled;
  final ValueChanged<bool> onBypassLocalChanged;
  final ValueChanged<bool> onSplitDnsChanged;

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

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          SwitchListTile(
            value: bypassLocalNetwork,
            onChanged: onBypassLocalChanged,
            secondary: const Icon(
              Icons.router_outlined,
              color: AppColors.statusConnected,
            ),
            title: Text(
              l10n.routingBypassLanTitle,
              style: AppTypography.labelLarge.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              l10n.routingBypassLanDesc,
              style: AppTypography.caption.copyWith(color: textSecondary),
            ),
          ),
          Divider(height: 1, indent: 56, color: border),
          SwitchListTile(
            value: splitDnsEnabled,
            onChanged: onSplitDnsChanged,
            secondary: const Icon(
              Icons.dns_outlined,
              color: AppColors.accentCool,
            ),
            title: Text(
              l10n.routingSplitDnsTitle,
              style: AppTypography.labelLarge.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              l10n.routingSplitDnsDesc,
              style: AppTypography.caption.copyWith(color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.statusError
            .withOpacity(SplitTunnelConstants.errorBannerBackgroundOpacity),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.statusError
              .withOpacity(SplitTunnelConstants.errorBannerBorderOpacity),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.statusError),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.statusError,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _EmptyRulesHint extends StatelessWidget {
  const _EmptyRulesHint({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        children: [
          Icon(
            Icons.alt_route_rounded,
            size: SplitTunnelConstants.emptyStateIconSize,
            color: secondary
                .withOpacity(SplitTunnelConstants.emptyStateIconOpacity),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium.copyWith(color: secondary),
          ),
        ],
      ),
    );
  }
}
