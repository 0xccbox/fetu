import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../models/route_check_result.dart';
import '../models/rule_action.dart';
import '../services/regional_pack_catalog.dart';
import '../services/smart_service_catalog.dart';
import 'rule_l10n.dart';

/// Карточка быстрого добавления сайта/сервиса и 1-тап проверки маршрута.
///
/// Пользователь может вставить любую ссылку (`https://m.youtube.com/watch?v=...`)
/// или начать вводить название сервиса («ютуб», «chatgpt») — карточка сразу
/// покажет, куда сейчас идёт сайт, и даст кнопки «Через VPN» / «Напрямую».
class QuickSiteActionCard extends StatefulWidget {
  /// Создаёт карточку.
  const QuickSiteActionCard({
    super.key,
    required this.onCheckRoute,
    required this.onAddSite,
    required this.onPickCatalogApp,
    required this.showBlockAction,
  });

  /// Колбэк проверки маршрута (чистый синхронный запрос к контроллеру).
  final RouteCheckResult? Function(String input) onCheckRoute;

  /// Колбэк добавления сайта/URL с выбранным действием.
  final Future<bool> Function(String input, RuleAction action) onAddSite;

  /// Колбэк добавления популярного сервиса со всеми его CDN-доменами.
  final Future<bool> Function(SmartService app, RuleAction action)
      onPickCatalogApp;

  /// Показывать ли кнопку «Заблокировать» (Advanced-режим).
  final bool showBlockAction;

  @override
  State<QuickSiteActionCard> createState() => _QuickSiteActionCardState();
}

class _QuickSiteActionCardState extends State<QuickSiteActionCard> {
  final TextEditingController _inputController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _submitSite(RuleAction action) async {
    final text = _query.trim();
    if (text.isEmpty) return;
    final ok = await widget.onAddSite(text, action);
    if (ok && mounted) {
      _inputController.clear();
      setState(() => _query = '');
    }
  }

  Future<void> _submitCatalogApp(SmartService app, RuleAction action) async {
    final ok = await widget.onPickCatalogApp(app, action);
    if (ok && mounted) {
      _inputController.clear();
      setState(() => _query = '');
    }
  }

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

    final checkResult =
        _query.trim().isNotEmpty ? widget.onCheckRoute(_query) : null;
    final suggestions = _query.trim().isNotEmpty
        ? SmartServiceCatalog.search(_query, limit: 4)
        : SmartServiceCatalog.all.take(5).toList(growable: false);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _inputController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _inputController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              hintText: l10n.routingQuickInputHint,
              hintStyle: AppTypography.bodySmall.copyWith(color: textSecondary),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: border),
              ),
            ),
          ),
          if (checkResult != null) ...[
            const SizedBox(height: 10),
            _RouteCheckBanner(
              result: checkResult,
              textPrimary: textPrimary,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _submitSite(RuleAction.proxy),
                  icon: const Icon(Icons.vpn_lock_rounded, size: 16),
                  label: Text(l10n.routingQuickActionProxy),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _submitSite(RuleAction.direct),
                  icon: const Icon(Icons.bolt_rounded, size: 16),
                  label: Text(l10n.routingQuickActionDirect),
                ),
                if (widget.showBlockAction)
                  OutlinedButton.icon(
                    onPressed: () => _submitSite(RuleAction.block),
                    icon: const Icon(Icons.block_rounded, size: 16),
                    label: Text(l10n.routingQuickActionBlock),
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
                    label: Text(
                      service.name,
                      style: AppTypography.caption.copyWith(color: textPrimary),
                    ),
                    onPressed: () => _submitCatalogApp(
                      service,
                      service.suggestedAction,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RouteCheckBanner extends StatelessWidget {
  const _RouteCheckBanner({
    required this.result,
    required this.textPrimary,
    required this.textSecondary,
  });

  final RouteCheckResult result;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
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
    final accent = switch (result.action) {
      RuleAction.proxy => AppColors.accentCool,
      RuleAction.direct => AppColors.statusConnected,
      RuleAction.block => AppColors.statusError,
    };

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$statusText ($sourceText)',
            style: AppTypography.bodySmall.copyWith(
              color: textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (result.hasServiceGroup) ...[
            const SizedBox(height: 4),
            Text(
              l10n.routingServiceGroupHint(
                result.recognizedServiceName!,
                result.serviceDomains.length,
              ),
              style: AppTypography.caption.copyWith(color: textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
