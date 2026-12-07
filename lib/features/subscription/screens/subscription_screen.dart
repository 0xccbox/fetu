import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/focus_highlight_box.dart';
import '../../../design_system/layout/adaptive_body.dart';
import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import '../../connection/controllers/connection_controller.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../split_tunnel/controllers/split_tunnel_controller.dart';
import '../../split_tunnel/models/split_rule.dart';
import '../controllers/subscription_controller.dart';
import '../models/provider_cabinet.dart';
import '../models/subscription.dart';
import '../models/subscription_node.dart';
import '../widgets/node_list_tile.dart';
import '../widgets/provider_announcement_banner.dart';
import '../widgets/provider_card_tile.dart';
import '../widgets/provider_rules_tile.dart';
import '../widgets/subscription_actions.dart';
import '../widgets/subscription_card.dart';
import '../widgets/subscription_empty_state.dart';

/// Экран подписки и кабинета провайдера.
///
/// Тонкий оркестратор: брендинг в закреплённой шапке, объявления,
/// аккаунт, карточки провайдера, split-правила и узлы; вся логика —
/// в контроллерах.
class SubscriptionScreen extends StatefulWidget {
  /// Создаёт экран для указанного [controller] или основного из дерева.
  const SubscriptionScreen({super.key, this.controller});

  /// Опциональный контроллер (например, дополнительного провайдера).
  final SubscriptionController? controller;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  final Set<String> _dismissedAnnouncements = <String>{};

  Future<void> _connectNode(
    BuildContext context,
    SubscriptionNode node,
    Subscription subscription,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final connection = context.read<ConnectionController>();
    try {
      await connection.connect(
        node.toServerNode(),
        origin: node,
        fallbackNodes: node.toProtocolCandidates(),
        relayCandidates: subscription.resolveRelayCandidates(node),
      );
      if (context.mounted) {
        _showMessage(context, l10n.subConnectingTo(node.name));
      }
    } on StateError catch (e) {
      // Ошибки конвертации узла не содержат адресов/URL.
      if (context.mounted) _showMessage(context, e.message);
    } catch (_) {
      if (context.mounted) {
        final error = connection.errorCode;
        _showMessage(
          context,
          error == null
              ? l10n.subConnectFailed(node.name)
              : UxTerminologyTranslator.connectionErrorLabel(l10n, error),
        );
      }
    }
  }

  Future<void> _applyProviderRules(
    BuildContext context,
    List<SplitRule> rules,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final split = context.read<SplitTunnelController>();
    await split.applyProviderRules(rules);
    if (context.mounted) {
      final code = split.errorCode;
      _showMessage(
        context,
        code == null
            ? l10n.subProviderRulesApplied(rules.length)
            : UxTerminologyTranslator.splitTunnelErrorLabel(l10n, code),
      );
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyValue(BuildContext context, String value) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: value));
    if (context.mounted) _showMessage(context, l10n.subCopied(value));
  }

  @override
  Widget build(BuildContext context) {
    final explicit = widget.controller;
    if (explicit != null) {
      return ListenableBuilder(
        listenable: explicit,
        builder: (context, _) => _buildScreen(context, explicit),
      );
    }
    return _buildScreen(context, context.watch<SubscriptionController>());
  }

  Widget _buildScreen(BuildContext context, SubscriptionController controller) {
    final l10n = AppLocalizations.of(context)!;
    final subscription = controller.subscription;
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    final providerName = subscription?.branding?.appName ??
        subscription?.name ??
        l10n.subDefaultTitle;
    final announcements =
        subscription?.cabinet?.activeAnnouncements ?? const <Announcement>[];
    final cards = subscription?.cabinet?.customCards ?? const <ProviderCard>[];
    final badgesMap = {
      for (final badge
          in subscription?.cabinet?.nodeBadges ?? const <NodeBadge>[])
        badge.id: badge,
    };

    return RouteEscapeScope(
      child: Scaffold(
        backgroundColor: context.palette.background,
        body: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: CustomScrollView(
            slivers: [
              // Sticky-шапка брендинга провайдера.
              SliverAppBar(
                pinned: true,
                expandedHeight: 96,
                collapsedHeight: 64,
                backgroundColor: context.palette.surface,
                title: Text(
                  providerName,
                  style: AppTypography.h3.copyWith(color: textPrimary),
                ),
                actions: [
                  if (controller.subscriptionUrl != null)
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: l10n.subTooltipRefresh,
                      onPressed: () => refreshSubscriptionFlow(
                        context,
                        target: controller,
                      ),
                    ),
                  if (subscription != null)
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: l10n.subTooltipRemove,
                      onPressed: controller.isLoading
                          ? null
                          : () => removeSubscriptionFlow(
                                context,
                                target: controller,
                              ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: controller.restoreFailed
                        ? l10n.homeUseForSession
                        : l10n.subTooltipAdd,
                    onPressed: controller.isLoading
                        ? null
                        : () => addSubscriptionFlow(
                              context,
                              sessionOnly: controller.restoreFailed,
                            ),
                  ),
                ],
                bottom: controller.isLoading
                    ? const PreferredSize(
                        preferredSize: Size.fromHeight(4),
                        child: LinearProgressIndicator(minHeight: 4),
                      )
                    : null,
                flexibleSpace: FlexibleSpaceBar(
                  background: _BrandingHeader(
                    companyName: subscription?.branding?.companyName,
                    websiteUrl: subscription?.branding?.websiteUrl ??
                        subscription?.branding?.telegramUrl,
                    textColor: textSecondary,
                  ),
                ),
              ),
              if (subscription == null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: SubscriptionEmptyState(
                    expired: controller.isExpired,
                    restoreFailed: controller.restoreFailed,
                    loading: controller.isLoading,
                    onSessionImport:
                        controller.restoreFailed && !controller.isLoading
                            ? () => addSubscriptionFlow(
                                  context,
                                  sessionOnly: true,
                                )
                            : null,
                    onSubmitUrl:
                        !controller.isExpired && !controller.restoreFailed
                            ? (url) => submitSubscriptionUrlFlow(context, url)
                            : null,
                    onAction: controller.isLoading
                        ? null
                        : controller.restoreFailed
                            ? controller.initialize
                            : () => addSubscriptionFlow(context),
                  ),
                )
              else
                AdaptiveSliverBody(
                  slivers: _contentSlivers(
                    context,
                    subscription,
                    announcements,
                    cards,
                    badgesMap,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Сборка контента кабинета (лениво, через SliverChildBuilderDelegate).
  List<Widget> _contentSlivers(
    BuildContext context,
    Subscription subscription,
    List<Announcement> announcements,
    List<ProviderCard> cards,
    Map<String, NodeBadge> badgesMap,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final textSecondary = context.palette.textSecondary;
    final splitTunnel = subscription.splitTunnel;
    final providerRules =
        splitTunnel?.enabled == true ? splitTunnel!.toSplitRules() : null;
    final nodes = subscription.nodes;

    final headerItems = <Widget>[
      for (final announcement in announcements)
        if (!_dismissedAnnouncements.contains(announcement.id))
          ProviderAnnouncementBanner(
            announcement: announcement,
            onDismiss: () => setState(() {
              _dismissedAnnouncements.add(announcement.id);
            }),
          ),
      if (subscription.cabinet?.account != null)
        SubscriptionCard(account: subscription.cabinet!.account!)
      else
        SubscriptionSummaryCard(subscription: subscription),
      for (final card in cards)
        ProviderCardTile(
          card: card,
          onCopy: card.copyValue == null
              ? null
              : () => _copyValue(context, card.copyValue!),
        ),
      if (providerRules != null)
        ProviderRulesTile(
          rulesCount: providerRules.length,
          hasLegacyGeoIpCountries:
              providerRules.any((rule) => rule.hasLegacyGeoIpCountries),
          onApply: () => _applyProviderRules(context, providerRules),
        ),
      _SectionLabel(l10n.subSectionServers, textColor: textSecondary),
    ];

    return [
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => headerItems[index],
          childCount: headerItems.length,
        ),
      ),
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => NodeListTile(
            node: nodes[index],
            badges: badgesMap,
            onConnect: () => _connectNode(context, nodes[index], subscription),
          ),
          childCount: nodes.length,
        ),
      ),
      const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
    ];
  }
}

/// Шапка брендинга (фон pinned app bar).
class _BrandingHeader extends StatelessWidget {
  const _BrandingHeader({
    required this.companyName,
    required this.websiteUrl,
    required this.textColor,
  });

  final String? companyName;
  final String? websiteUrl;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    if (companyName == null && websiteUrl == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(72, 0, 16, 26),
        child: Text(
          [companyName, websiteUrl].whereType<String>().join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(color: textColor),
        ),
      ),
    );
  }
}

/// Метка секции.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, {required this.textColor});

  final String title;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.overline.copyWith(color: textColor),
      ),
    );
  }
}
