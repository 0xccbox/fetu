import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/app_collapse.dart';
import '../../../design_system/components/app_notice.dart';
import '../../../design_system/components/focus_highlight_box.dart';
import '../../../design_system/layout/adaptive_body.dart';
import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import '../controllers/subscription_controller.dart';
import '../models/cabinet_content.dart';
import '../models/cabinet_shortcut.dart';
import '../models/provider_cabinet.dart';
import '../models/subscription.dart';
import '../services/cabinet_api_client.dart';
import '../services/cabinet_dashboard_resolver.dart';
import '../services/cabinet_dashboard_tidy.dart';
import '../services/subscription_url_policy.dart';
import '../widgets/dashboard/cabinet_devices_sheet.dart';
import '../widgets/dashboard/cabinet_link_flow.dart';
import '../widgets/dashboard/dashboard_message_card.dart';
import '../widgets/dashboard/dashboard_summary_card.dart';
import '../widgets/device_share_sheet.dart';
import '../widgets/home_server_list_header.dart';
import '../widgets/provider_card_tile.dart';
import '../widgets/subscription_actions.dart';
import '../widgets/subscription_empty_state.dart';

/// Экран подписки и кабинета провайдера.
///
/// Тонкий оркестратор: брендинг в закреплённой шапке и дашборд профиля —
/// сообщения, плашка аккаунта и ярлыки провайдера. Правила провайдера здесь
/// не показываются: они применяются автоматически. Список серверов
/// здесь не дублируется (он на главном экране). Вся логика — в контроллерах.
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

  /// Нажатие на кнопку дашборда: ссылка (с проверкой) или Cabinet API.
  Future<void> _onAction(
    BuildContext context,
    SubscriptionController controller,
    CabinetAction action,
  ) async {
    if (action.type == CabinetActionType.openUrl) {
      await openCabinetLink(
        context,
        action.url,
        trustedHosts: controller.trustedLinkHosts,
      );
      return;
    }
    final api = controller.subscription?.cabinet?.dashboard?.api;
    final client = CabinetApiClient.create(
      config: api,
      subscriptionUrl: controller.subscriptionUrl,
    );
    if (client == null || api == null) {
      _showMessage(
        context,
        AppLocalizations.of(context)!.cabinetErrUnavailable,
        tone: AppNoticeTone.error,
      );
      return;
    }
    await showCabinetDevicesSheet(
      context,
      client: client,
      config: api,
      subscriptionUrl: controller.subscriptionUrl,
    );
  }

  /// Нажатие на кнопку плашки: ссылка (с проверкой) или управление устройствами.
  Future<void> _onShortcut(
    BuildContext context,
    SubscriptionController controller,
    CabinetShortcut shortcut,
  ) async {
    final action = shortcut.action;
    if (action != null) return _onAction(context, controller, action);
    final url = shortcut.url;
    if (url == null) return;
    await openCabinetLink(
      context,
      url,
      trustedHosts: controller.trustedLinkHosts,
    );
  }

  void _showMessage(
    BuildContext context,
    String message, {
    AppNoticeTone tone = AppNoticeTone.success,
  }) {
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: message,
        tone: tone,
        icon: tone == AppNoticeTone.success ? Icons.copy_rounded : null,
      ),
    );
  }

  Future<void> _copyValue(BuildContext context, String value) async {
    final l10n = AppLocalizations.of(context)!;
    await copySensitiveText(value);
    if (context.mounted) {
      _showMessage(
        context,
        SubscriptionUrlPolicy.isSecureHttps(value)
            ? l10n.subLinkCopiedSafely
            : l10n.subCopiedSafely,
      );
    }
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

    final langCode = Localizations.localeOf(context).languageCode;
    final providerName = _firstNonEmpty(
      [
        subscription?.branding?.appName,
        subscription?.name,
        subscription?.cabinet?.dashboard?.title?.resolve(langCode),
      ],
      fallback: l10n.subDefaultTitle,
    );
    final cards = subscription?.cabinet?.customCards ?? const <ProviderCard>[];

    return RouteEscapeScope(
      child: Scaffold(
        backgroundColor: context.palette.background,
        body: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: CustomScrollView(
            slivers: [
              // Sticky-шапка: название проекта и те же кнопки, что на главном.
              SliverAppBar(
                pinned: true,
                backgroundColor: context.palette.surface,
                title: Text(
                  providerName,
                  style: AppTypography.h3.copyWith(color: textPrimary),
                ),
                actions: [
                  SubscriptionActionsCapsule(
                    enabled: !controller.isLoading,
                    onRefresh: controller.subscriptionUrl == null ||
                            (controller.restoreFailed &&
                                !controller.sessionOnly)
                        ? null
                        : () => refreshSubscriptionFlow(
                              context,
                              target: controller,
                            ),
                    onShare: subscription == null ||
                            controller.isExpired ||
                            (controller.subscriptionUrl ?? '').trim().isEmpty
                        ? null
                        : () => showDeviceShareSheet(
                              context,
                              initialProvider: controller,
                            ),
                    onRemove: subscription == null
                        ? null
                        : () => removeSubscriptionFlow(
                              context,
                              target: controller,
                            ),
                  ),
                  const SizedBox(width: 8),
                ],
                bottom: controller.isLoading
                    ? const PreferredSize(
                        preferredSize: Size.fromHeight(4),
                        child: LinearProgressIndicator(minHeight: 4),
                      )
                    : null,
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
                    onResetProtectedStorage:
                        controller.restoreFailed && !controller.isLoading
                            ? () => resetProtectedStorageFlow(context)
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
                    controller,
                    subscription,
                    cards,
                    providerName,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Сборка дашборда профиля: сообщения, плашка аккаунта, карточки, ярлыки.
  List<Widget> _contentSlivers(
    BuildContext context,
    SubscriptionController controller,
    Subscription subscription,
    List<ProviderCard> cards,
    String fallbackTitle,
  ) {
    // Повторы (кнопка «Кабинет» в сообщении, ярлык с той же ссылкой) убраны.
    final resolved = CabinetDashboardResolver.resolve(subscription);
    final dashboard = CabinetDashboardTidy.forProfile(resolved);
    final shortcuts = CabinetDashboardTidy.shortcuts(resolved);
    final trustedHosts = controller.trustedLinkHosts;

    final items = <Widget>[
      for (final message in dashboard.messagesFor('profile'))
        if (!_dismissedAnnouncements.contains(message.id))
          DashboardMessageCard(
            message: message,
            onDismiss: () => setState(() {
              _dismissedAnnouncements.add(message.id);
            }),
            onAction: (url) => openCabinetLink(
              context,
              url,
              trustedHosts: trustedHosts,
            ),
          ),
      DashboardSummaryCard(
        dashboard: dashboard,
        fallbackTitle: fallbackTitle,
        shortcuts: shortcuts,
        onShortcut: (shortcut) => _onShortcut(context, controller, shortcut),
        onCopy: (value) => _copyValue(context, value),
      ),
      for (final card in CabinetDashboardTidy.usefulCards(cards))
        ProviderCardTile(
          card: card,
          onCopy: card.copyValue == null
              ? null
              : () => _copyValue(context, card.copyValue!),
        ),
    ];

    return [
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => AppStaggeredReveal(
            index: index,
            offset: const Offset(0, 0.05),
            child: items[index],
          ),
          childCount: items.length,
        ),
      ),
      const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
    ];
  }

  static String _firstNonEmpty(
    List<String?> candidates, {
    required String fallback,
  }) {
    for (final raw in candidates) {
      final trimmed = raw?.trim();
      if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    }
    return fallback;
  }
}
