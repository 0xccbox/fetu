import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../settings/widgets/settings_card.dart';
import '../models/route_check_result.dart';
import '../models/rule_action.dart';
import '../services/regional_pack_catalog.dart';
import '../services/smart_service_catalog.dart';
import 'rule_l10n.dart';

/// Карточка «добавить сайт»: одно поле и два понятных действия.
///
/// Пользователь вставляет ссылку или пишет название сервиса («ютуб»,
/// «chatgpt»). Карточка показывает, куда сайт идёт сейчас, и предлагает
/// «Через VPN» или «Напрямую». Пока поле пустое, показывается только оно.
class QuickSiteActionCard extends StatefulWidget {
  /// Создаёт карточку.
  const QuickSiteActionCard({
    super.key,
    required this.onCheckRoute,
    required this.onAddSite,
    required this.onPickCatalogApp,
  });

  /// Колбэк проверки маршрута (чистый синхронный запрос к контроллеру).
  final RouteCheckResult? Function(String input) onCheckRoute;

  /// Колбэк добавления сайта/URL с выбранным действием.
  final Future<bool> Function(String input, RuleAction action) onAddSite;

  /// Колбэк добавления популярного сервиса со всеми его CDN-доменами.
  final Future<bool> Function(SmartService app, RuleAction action)
      onPickCatalogApp;

  @override
  State<QuickSiteActionCard> createState() => _QuickSiteActionCardState();
}

/// Состояние поля ввода: текст запроса и очистка после добавления.
class _QuickSiteActionCardState extends State<QuickSiteActionCard> {
  final TextEditingController _inputController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  /// Очищает поле и сбрасывает проверку маршрута.
  void _clear() {
    _inputController.clear();
    setState(() => _query = '');
  }

  /// Добавляет введённый сайт с действием [action]; поле очищается при успехе.
  Future<void> _submitSite(RuleAction action) async {
    final text = _query.trim();
    if (text.isEmpty) return;
    final ok = await widget.onAddSite(text, action);
    if (ok && mounted) _clear();
  }

  /// Добавляет сервис из каталога со всеми его доменами и CDN.
  Future<void> _submitCatalogApp(SmartService app) async {
    final ok = await widget.onPickCatalogApp(app, app.suggestedAction);
    if (ok && mounted) _clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final query = _query.trim();
    final checkResult = query.isNotEmpty ? widget.onCheckRoute(query) : null;
    final suggestions = query.isNotEmpty
        ? SmartServiceCatalog.search(query, limit: 3)
        : const <SmartService>[];

    return SettingsCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DpadSingleLineFieldScope(
              controller: _inputController,
              child: TextField(
                controller: _inputController,
                onChanged: (value) => setState(() => _query = value),
                onSubmitted: (_) => _submitSite(RuleAction.proxy),
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: scheme.onSurface.withOpacity(0.06),
                  prefixIcon: const Icon(Icons.add_link_rounded, size: 20),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          tooltip: l10n.actionClear,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: _clear,
                        )
                      : null,
                  hintText: l10n.routingQuickInputHint,
                  hintStyle: AppTypography.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (checkResult != null) ...[
              const SizedBox(height: 10),
              _RouteCheckBanner(result: checkResult),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => _submitSite(RuleAction.proxy),
                      icon: const Icon(Icons.vpn_lock_rounded, size: 18),
                      label: Text(l10n.routingQuickActionProxy),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => _submitSite(RuleAction.direct),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: Text(l10n.routingQuickActionDirect),
                    ),
                  ),
                ],
              ),
            ],
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final service in suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 16),
                      label: Text(service.name),
                      onPressed: () => _submitCatalogApp(service),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Одна строка-вывод: куда сайт идёт сейчас и почему.
class _RouteCheckBanner extends StatelessWidget {
  const _RouteCheckBanner({required this.result});

  final RouteCheckResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    final statusText = switch (result.action) {
      RuleAction.proxy => l10n.routingCheckResultProxy(result.domain),
      RuleAction.direct => l10n.routingCheckResultDirect(result.domain),
      RuleAction.block => l10n.routingCheckResultBlock(result.domain),
    };
    final packLabel = result.matchedPackTitle ??
        (result.matchedPackId != null
            ? RegionalPackCatalog.byId(result.matchedPackId!)
                    ?.localizedTitle(l10n) ??
                result.matchedPackId!
            : '');
    final sourceText = switch (result.source) {
      RouteMatchSource.userRule => l10n.routingCheckSourceUser,
      RouteMatchSource.packRule => l10n.routingCheckSourcePack(packLabel),
      RouteMatchSource.defaultMode => l10n.routingCheckSourceMode,
    };
    final viaVpn = result.action == RuleAction.proxy;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: viaVpn
            ? brand.withOpacity(0.12)
            : scheme.onSurface.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            viaVpn ? Icons.vpn_lock_rounded : Icons.bolt_rounded,
            size: 20,
            color: viaVpn ? brand : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusText,
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  sourceText,
                  style: AppTypography.caption.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (result.hasServiceGroup)
                  Text(
                    l10n.routingServiceGroupHint(
                      result.recognizedServiceName!,
                      result.serviceDomains.length,
                    ),
                    style: AppTypography.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
