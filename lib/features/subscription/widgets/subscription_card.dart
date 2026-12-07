import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../models/provider_cabinet.dart';
import '../models/subscription.dart';

/// Карточка аккаунта из кабинета провайдера: тариф, трафик, устройства.
class SubscriptionCard extends StatelessWidget {
  /// Создаёт карточку.
  const SubscriptionCard({super.key, required this.account});

  /// Данные аккаунта.
  final AccountInfo account;

  String _trafficLabel(AppLocalizations l10n) {
    if (account.traffic.limitBytes <= 0) {
      return '${_formatBytes(l10n, account.traffic.usedBytes)} · '
          '${l10n.trafficUnlimited}';
    }
    return '${_formatBytes(l10n, account.traffic.usedBytes)} '
        '${l10n.trafficOutOf} '
        '${_formatBytes(l10n, account.traffic.limitBytes)}';
  }

  static String _formatBytes(AppLocalizations l10n, int bytes) {
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(1)} ${l10n.unitGigabytes}';
    }
    if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(0)} ${l10n.unitMegabytes}';
    }
    return '$bytes ${l10n.unitBytes}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final accent = account.isExpired ? AppColors.errorFor(brightness) : brand;
    final localeTag = Localizations.localeOf(context).toLanguageTag();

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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.workspace_premium_outlined, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        account.planName.isEmpty
                            ? l10n.accountPlanNotSpecified
                            : account.planName,
                        style: AppTypography.h4.copyWith(color: textPrimary),
                      ),
                      Text(
                        account.isExpired
                            ? l10n.accountExpiredLabel
                            : account.status,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.badge.copyWith(color: accent),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (account.traffic.limitBytes > 0) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: account.traffic.usedFraction,
                  minHeight: 6,
                  backgroundColor: context.palette.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation<Color>(brand),
                ),
              ),
              const SizedBox(height: 8),
            ],
            _infoRow(context, Icons.data_usage_outlined, _trafficLabel(l10n)),
            if (account.traffic.resetAt != null)
              _infoRow(
                context,
                Icons.restart_alt_rounded,
                l10n.subTrafficResetAt(
                  DateFormat.yMd(localeTag)
                      .format(account.traffic.resetAt!.toLocal()),
                ),
              ),
            _infoRow(
              context,
              Icons.devices_outlined,
              l10n.accountDevices(
                account.devices.currentCount,
                account.devices.maxLimit,
              ),
            ),
            if (account.billing.balanceFormatted != null)
              _infoRow(
                context,
                Icons.account_balance_wallet_outlined,
                l10n.accountBalance(account.billing.balanceFormatted!),
              ),
            if (account.expireAt != null)
              _infoRow(
                context,
                Icons.event_outlined,
                l10n.accountValidUntil(
                  DateFormat.yMd(localeTag).format(account.expireAt!.toLocal()),
                ),
                color: textSecondary,
              ),
            if (_safeHttpsUri(account.devices.manageUrl) != null ||
                _safeHttpsUri(account.billing.renewUrl) != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_safeHttpsUri(account.devices.manageUrl) case final uri?)
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () => _openExternal(context, l10n, uri),
                        icon: const Icon(Icons.devices_outlined, size: 17),
                        label: Text(l10n.subManageDevicesAction),
                      ),
                    ),
                  if (_safeHttpsUri(account.billing.renewUrl) case final uri?)
                    SizedBox(
                      height: 48,
                      child: FilledButton.tonalIcon(
                        onPressed: () => _openExternal(context, l10n, uri),
                        icon: const Icon(Icons.autorenew_rounded, size: 17),
                        label: Text(l10n.subRenewAction),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Uri? _safeHttpsUri(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    return uri;
  }

  static Future<void> _openExternal(
    BuildContext context,
    AppLocalizations l10n,
    Uri uri,
  ) async {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.subOpenLinkFailed)));
    }
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String label, {
    Color? color,
  }) {
    final textSecondary = context.palette.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color ?? textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall
                  .copyWith(color: color ?? textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Базовая сводка подписки, если провайдер не передал блок `cabinet.account`.
class SubscriptionSummaryCard extends StatelessWidget {
  /// Создаёт карточку сводки по [subscription].
  const SubscriptionSummaryCard({super.key, required this.subscription});

  /// Подписка пользователя.
  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final accent = subscription.isExpired
        ? AppColors.errorFor(brightness)
        : AppColors.brandFor(brightness);
    final localeTag = Localizations.localeOf(context).toLanguageTag();

    return Card(
      color: context.palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.palette.border),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.badge_outlined, color: accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    subscription.name.isEmpty
                        ? l10n.subCabinetFallbackSummary
                        : subscription.name,
                    style: AppTypography.h4.copyWith(color: textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              l10n.subCabinetNodesCount(subscription.nodes.length),
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
            if (subscription.expireAt != null) ...[
              const SizedBox(height: 4),
              Text(
                l10n.accountValidUntil(
                  DateFormat.yMd(localeTag)
                      .format(subscription.expireAt!.toLocal()),
                ),
                style: AppTypography.bodySmall.copyWith(color: textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
