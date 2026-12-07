import 'dart:io' show Platform;

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/split_tunnel_constants.dart';
import '../../../../design_system/design_system.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../../settings/widgets/settings_card.dart';
import '../../settings/widgets/settings_row.dart';
import '../../settings/widgets/settings_value_pill.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/routing_mode.dart';
import '../models/routing_pack.dart';
import '../models/rule_action.dart';
import '../services/regional_pack_catalog.dart';
import '../services/routing_snapshot_builder.dart';
import '../services/smart_service_catalog.dart';
import 'app_picker_sheet.dart';
import 'quick_site_action_card.dart';
import 'region_picker_row.dart';
import 'routing_mode_selector.dart';
import 'routing_pack_tile.dart';
import 'site_rule_tile.dart';

/// Содержимое шторки раздельного туннелирования.
///
/// Три блока, одинаковые в простом и расширенном режимах:
/// 1. «Режим работы» — три варианта в один тап (+ страна для умного режима);
/// 2. «Готовые списки» — включаемые тумблером наборы сайтов;
/// 3. «Мои сайты» — добавить сайт одной строкой и список своих сайтов.
/// Технические правила (regex, CIDR, `.srs`) намеренно не показываются.
class SplitTunnelBody extends StatelessWidget {
  /// Создаёт тело интерфейса Split Tunneling.
  const SplitTunnelBody({
    super.key,
    this.scrollController,
    this.bottomPadding = SplitTunnelConstants.rulesListBottomPadding,
    this.showAppsRowOverride,
  });

  /// Опциональный скролл-контроллер (для `DraggableScrollableSheet`).
  final ScrollController? scrollController;

  /// Нижний отступ списка.
  final double bottomPadding;

  /// Тестовое переопределение видимости выбора Android-приложений.
  final bool? showAppsRowOverride;

  /// Показывает локализованную ошибку контроллера, если она есть.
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

  /// Короткое подтверждение «Добавлено: …».
  void _showAddedSnack(BuildContext context, String target) {
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.routingQuickAdded(target))),
      );
  }

  /// Применяет изменение и показывает ошибку, если контроллер её вернул.
  Future<void> _apply(
    BuildContext context,
    SplitTunnelController controller,
    Future<void> Function() change,
  ) async {
    await change();
    if (context.mounted) _showErrorIfAny(context, controller);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SplitTunnelController>();
    // Списки провайдера показываются всегда: если в режиме не действуют —
    // приглушены с пояснением, а не пропадают.
    final providerPacks = controller.providerPacks;
    final hasProviderLists = providerPacks.isNotEmpty;
    // Встроенные списки Fetu: только те, что действуют в текущем режиме.
    final catalogPacks = [
      for (final pack
          in RegionalPackCatalog.packsForRegion(controller.regionCode))
        if (_isShown(pack, controller.mode)) pack,
    ];
    final mySites = controller.userRules;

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
        // 1. Режим работы (+ страна для умного режима).
        _SectionHeader(l10n.routingSectionMode),
        RoutingModeSelector(
          selected: controller.mode,
          onSelected: (mode) => _apply(
            context,
            controller,
            () => controller.setRoutingMode(mode),
          ),
        ),
        if (controller.mode == RoutingMode.smart)
          RegionPickerRow(
            regionCode: controller.regionCode,
            onChanged: (code) => _apply(
              context,
              controller,
              () => controller.setRegionCode(code),
            ),
          ),
        // 2а. Списки активного провайдера — отдельный блок с его названием.
        if (providerPacks.isNotEmpty) ...[
          _SectionHeader(
            controller.providerName == null
                ? l10n.routingSectionProviderPacks
                : l10n.routingSectionProviderNamed(controller.providerName!),
          ),
          SettingsCard(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  for (final pack in providerPacks)
                    _packTile(context, controller, pack),
                ],
              ),
            ),
          ),
        ],
        // 2б. Встроенные списки Fetu и обход домашней сети.
        _SectionHeader(l10n.routingSectionLists),
        if (!hasProviderLists) _Hint(l10n.routingNoProviderLists),
        _Hint(_listsHint(l10n, controller.mode)),
        SettingsCard(
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final pack in catalogPacks)
                  _packTile(context, controller, pack),
                PopoverTile.toggle(
                  icon: Icons.router_outlined,
                  title: l10n.routingBypassLanTitle,
                  hint: l10n.routingBypassLanDesc,
                  value: controller.bypassLocalNetwork,
                  onChanged: (v) => _apply(
                    context,
                    controller,
                    () => controller.setBypassLocalNetwork(v),
                  ),
                ),
              ],
            ),
          ),
        ),
        // 3. Свои сайты и Android-приложения: добавление и список личных правил.
        if (showAppsRowOverride ?? (!kIsWeb && Platform.isAndroid)) ...[
          const SizedBox(height: 12),
          SettingsCard(
            child: SettingsRow(
              leading: SettingsIconBadge(
                icon: Icons.apps_rounded,
                active: controller.appRules.isNotEmpty,
              ),
              title: l10n.settingsAppsSplitTitle,
              subtitle: l10n.settingsAppsSplitSubtitle,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: SettingsValuePill(
                    label:
                        l10n.settingsAppsSplitCount(controller.appRules.length),
                    icon: Icons.chevron_right_rounded,
                    active: controller.appRules.isNotEmpty,
                  ),
                ),
              ),
              onTap: () => showAppPickerSheet(context),
            ),
          ),
        ],
        _SectionHeader(l10n.routingSectionMySites),
        QuickSiteActionCard(
          onCheckRoute: controller.checkRoute,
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
        if (mySites.isEmpty)
          _EmptyHint(message: l10n.routingEmptyExceptions)
        else
          SiteRuleList(
            children: [
              for (final rule in mySites)
                SiteRuleTile(
                  key: ValueKey(rule.id),
                  rule: rule,
                  onToggle: (value) => _apply(
                    context,
                    controller,
                    () => controller.setRuleEnabled(rule.id, value),
                  ),
                  onDelete: () => _apply(
                    context,
                    controller,
                    () => controller.removeRule(rule.id),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  /// Строка-переключатель списка с применением и показом ошибок.
  Widget _packTile(
    BuildContext context,
    SplitTunnelController controller,
    RoutingPack pack,
  ) =>
      RoutingPackTile(
        pack: pack,
        enabled: controller.isPackEnabled(pack),
        effectiveInMode: RoutingSnapshotBuilder.isActionEffectiveInMode(
          pack.action,
          controller.mode,
        ),
        onChanged: (v) => _apply(
          context,
          controller,
          () => controller.setPackEnabled(pack.id, v),
        ),
      );

  /// Показывать ли список в режиме: только если он реально что-то делает.
  ///
  /// Встроенные списки «через VPN» (AI, видео и соцсети) нужны лишь в режиме
  /// «Только выбранные»: в остальных режимах через VPN и так идёт всё.
  /// Списки провайдера показываются везде, где их действие применимо.
  static bool _isShown(RoutingPack pack, RoutingMode mode) {
    if (!RoutingSnapshotBuilder.isActionEffectiveInMode(pack.action, mode)) {
      return false;
    }
    final catalogProxy = pack.source == RoutingPackSource.catalog &&
        pack.action == RuleAction.proxy;
    return !catalogProxy || mode == RoutingMode.selective;
  }

  /// Короткое объяснение под заголовком списков: что они делают в режиме.
  static String _listsHint(AppLocalizations l10n, RoutingMode mode) =>
      switch (mode) {
        RoutingMode.global => l10n.routingListsHintGlobal,
        RoutingMode.smart => l10n.routingListsHintSmart,
        RoutingMode.selective => l10n.routingListsHintSelective,
      };
}

/// Серая пояснительная строка под заголовком раздела.
class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Text(
        text,
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Красная плашка с ошибкой операции.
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
        borderRadius: BorderRadius.circular(14),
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

/// Заголовок раздела: капс, серый, с разрядкой.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 20, 6),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Пустое состояние списка «Моих сайтов».
class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTypography.bodySmall.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
