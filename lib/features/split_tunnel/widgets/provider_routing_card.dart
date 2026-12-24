import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/provider_routing_profile.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../models/rule_set_source_spec.dart';
import 'pack_sources_summary.dart';
import 'routing_action_widgets.dart';
import 'routing_feedback.dart';
import 'routing_section_parts.dart';

/// Блок «Правила сервисов»: автовыбор по активному VPN, ручное закрепление
/// провайдера и цельные («монолитные») карточки правил каждого сервиса.
class ProviderRoutingSection extends StatelessWidget {
  /// Создаёт секцию правил провайдеров.
  const ProviderRoutingSection({
    super.key,
    required this.controller,
    required this.strictIsolation,
  });

  /// Контроллер маршрутизации.
  final SplitTunnelController controller;

  /// Активна ли строгая изоляция (правила провайдера на паузе).
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final profiles = controller.providerProfiles;
    if (profiles.isEmpty) {
      return RoutingHint(l10n.routingNoProviderLists);
    }

    final hasMultiple = profiles.length > 1;
    final selectedId = controller.selectedProviderId;
    final effectiveSelectedId =
        selectedId != null && profiles.any((p) => p.id == selectedId)
            ? selectedId
            : null;
    final activeProfile = profiles.cast<ProviderRoutingProfile?>().firstWhere(
          (p) => p?.isActiveForRouting == true,
          orElse: () => profiles.first,
        );

    return Opacity(
      opacity: strictIsolation ? 0.45 : 1.0,
      child: ExcludeFocus(
        excluding: strictIsolation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RoutingSectionHeader(l10n.routingSectionProviders),
            if (hasMultiple)
              RoutingSurfaceCard(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: PopoverTile.toggle(
                    icon: Icons.autorenew_rounded,
                    title: l10n.routingProviderAutoTitle,
                    hint: activeProfile != null && activeProfile.name.isNotEmpty
                        ? l10n.routingProviderAutoDescActive(activeProfile.name)
                        : l10n.routingProviderAutoDescEmpty,
                    value: effectiveSelectedId == null,
                    onChanged: strictIsolation
                        ? null
                        : (auto) => applyRoutingChange(
                              context,
                              controller,
                              () => controller.setSelectedProviderId(
                                auto
                                    ? null
                                    : (activeProfile?.id ?? profiles.first.id),
                              ),
                            ),
                  ),
                ),
              ),
            for (final (index, profile) in profiles.indexed)
              AppStaggeredReveal(
                index: index,
                offset: const Offset(0, 0.04),
                child: _MonolithicProviderCard(
                  controller: controller,
                  profile: profile,
                  showSelector: hasMultiple,
                  isManuallyPinned: effectiveSelectedId == profile.id,
                  strictIsolation: strictIsolation,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MonolithicProviderCard extends StatelessWidget {
  const _MonolithicProviderCard({
    required this.controller,
    required this.profile,
    required this.showSelector,
    required this.isManuallyPinned,
    required this.strictIsolation,
  });

  final SplitTunnelController controller;
  final ProviderRoutingProfile profile;
  final bool showSelector;
  final bool isManuallyPinned;
  final bool strictIsolation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final title = profile.name.trim().isEmpty
        ? l10n.routingSectionProviderPacks
        : profile.name.trim();
    final isActive = profile.isActiveForRouting;
    final isEffectiveMode = !strictIsolation &&
        (controller.mode != RoutingMode.global ||
            profile.packs.any((p) => p.action == RuleAction.block));
    final enabled = controller.isProviderProfileEnabled(profile);
    final syncStatus = controller.syncStatusForProfile(profile);
    final refreshing = controller.refreshingProviderId == profile.id;

    final subtitle = _buildSubtitle(
      l10n,
      profile: profile,
      isEffectiveMode: isEffectiveMode,
      enabled: enabled,
      syncStatus: syncStatus,
    );
    final badge = _buildBadge(
      l10n,
      isActive: isActive,
      isPinned: isManuallyPinned,
      showSelector: showSelector,
    );

    final VoidCallback? rowTap = strictIsolation
        ? null
        : (showSelector && !isActive
            ? () => applyRoutingChange(
                  context,
                  controller,
                  () => controller.setSelectedProviderId(profile.id),
                )
            : (profile.hasRules && isEffectiveMode
                ? () => applyRoutingChange(
                      context,
                      controller,
                      () => controller.setProviderProfileEnabled(
                        profile,
                        !enabled,
                      ),
                    )
                : null));

    final showPinButton = showSelector && !isActive;
    final largeTextScale = MediaQuery.textScalerOf(context).scale(14) > 18;
    final profileSources = <RuleSetSourceSpec>[
      for (final pack in profile.packs) ...pack.effectiveRuleSetSources,
    ];
    final actionsMenu = profile.hasRules
        ? RoutingCardActionsMenu(
            busy: refreshing,
            enabled: !strictIsolation,
            actionsTooltip: l10n.routingPackActionsTooltip,
            refreshLabel: l10n.routingPackRefreshAction,
            deleteLabel: l10n.routingProviderRemoveTooltip,
            onRefresh: profile.hasRemoteRuleSets
                ? () => unawaited(
                      controller.refreshProviderRuleSets(profile.id),
                    )
                : null,
            onDelete: () => applyRoutingChange(
              context,
              controller,
              () => controller.removeProviderRuleSets(profile.id),
            ),
          )
        : null;

    return RoutingSurfaceCard(
      borderColor: isActive && enabled && isEffectiveMode
          ? brand.withValues(alpha: 0.32)
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stackPinAction = showPinButton &&
                  (largeTextScale || constraints.maxWidth < 260);
              final pinButton = TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: strictIsolation
                    ? null
                    : () => applyRoutingChange(
                          context,
                          controller,
                          () => controller.setSelectedProviderId(profile.id),
                        ),
                child: Text(l10n.routingProviderPinAction),
              );

              return Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 12, 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _ProviderHeaderTile(
                            title: title,
                            subtitle: subtitle,
                            badge: badge,
                            sources: profileSources,
                            active: isActive &&
                                profile.hasRules &&
                                enabled &&
                                isEffectiveMode,
                            toggled: !showPinButton && profile.hasRules
                                ? enabled
                                : null,
                            onTap: rowTap,
                          ),
                        ),
                        if (showPinButton && !stackPinAction) ...[
                          const SizedBox(width: 4),
                          pinButton,
                          if (actionsMenu != null) actionsMenu,
                        ] else if (!showPinButton && profile.hasRules) ...[
                          const SizedBox(width: 4),
                          ExcludeFocus(
                            child: ExcludeSemantics(
                              child: AppSwitch(
                                value: enabled,
                                enabled: isEffectiveMode,
                                onChanged: isEffectiveMode
                                    ? (v) => applyRoutingChange(
                                          context,
                                          controller,
                                          () => controller
                                              .setProviderProfileEnabled(
                                            profile,
                                            v,
                                          ),
                                        )
                                    : null,
                              ),
                            ),
                          ),
                          if (actionsMenu != null) actionsMenu,
                        ] else if (actionsMenu != null)
                          actionsMenu,
                      ],
                    ),
                    if (stackPinAction)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: pinButton,
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static String _buildSubtitle(
    AppLocalizations l10n, {
    required ProviderRoutingProfile profile,
    required bool isEffectiveMode,
    required bool enabled,
    required PackSyncStatus syncStatus,
  }) {
    if (!profile.hasRules) return l10n.routingProviderNoRulesDesc;
    if (!isEffectiveMode) return l10n.routingPackInactive;
    if (!enabled) return l10n.routingProviderSummaryDisabled;
    return switch (syncStatus) {
      PackSyncStatus.ready => l10n.routingProviderSummaryReady,
      PackSyncStatus.inlineOnly => l10n.routingProviderSummaryInline,
      PackSyncStatus.pending => l10n.routingProviderSummaryPending,
      PackSyncStatus.lkgFallback => l10n.routingProviderSummaryLkg,
      PackSyncStatus.failed => l10n.routingProviderSummaryFailed,
    };
  }

  static Widget? _buildBadge(
    AppLocalizations l10n, {
    required bool isActive,
    required bool isPinned,
    required bool showSelector,
  }) {
    if (isPinned && showSelector) {
      return RoutingStatusPill(
        label: l10n.routingProviderBadgePinned,
        tone: RoutingPillTone.positive,
      );
    }
    if (isActive && showSelector) {
      return RoutingStatusPill(
        label: l10n.routingProviderBadgeActive,
        tone: RoutingPillTone.positive,
      );
    }
    return null;
  }
}

class _ProviderHeaderTile extends StatelessWidget {
  const _ProviderHeaderTile({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.sources,
    required this.active,
    required this.toggled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget? badge;
  final List<RuleSetSourceSpec> sources;
  final bool active;
  final bool? toggled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: toggled == null,
        toggled: toggled,
        enabled: onTap != null,
        label: '$title. $subtitle',
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  RoutingIconBadge(
                    icon: Icons.verified_user_outlined,
                    active: active,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (badge != null) badge!,
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.caption.copyWith(
                            color: context.palette.textSecondary,
                          ),
                        ),
                        PackSourcesSummary(sources: sources),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
