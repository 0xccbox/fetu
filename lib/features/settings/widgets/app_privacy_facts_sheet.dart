import 'dart:async';
import 'dart:io';

import 'package:fetu/core/platform/app_signature_channel.dart';
import 'package:fetu/core/utils/app_version.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Открывает шторку «Что видит Fetu» с проверяемыми фактами о приложении.
Future<void> showAppPrivacyFactsSheet(BuildContext context) =>
    showAppSheet<void>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AppPrivacyFactsSheet(),
    );

/// Факты о приватности: только то, что подтверждается кодом и сборкой.
class AppPrivacyFactsSheet extends StatefulWidget {
  /// Создаёт шторку.
  const AppPrivacyFactsSheet({super.key});

  @override
  State<AppPrivacyFactsSheet> createState() => _AppPrivacyFactsSheetState();
}

class _AppPrivacyFactsSheetState extends State<AppPrivacyFactsSheet> {
  late final bool _isAndroid = !kIsWeb && Platform.isAndroid;
  late Future<String?> _signature = Future<String?>.value();

  @override
  void initState() {
    super.initState();
    if (_isAndroid) {
      _signature = androidSigningCertificateSha256();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.settingsFactsTitle, style: AppTypography.h3),
                    const SizedBox(height: 2),
                    Text(
                      l10n.settingsFactsSubtitle,
                      style: AppTypography.bodySmall
                          .copyWith(color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.settingsFactsClose,
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _FactRow(
            icon: Icons.insights_outlined,
            title: l10n.settingsFactsTelemetryTitle,
            value: l10n.settingsFactsTelemetryValue,
          ),
          _FactRow(
            icon: Icons.dns_outlined,
            title: l10n.settingsFactsServersTitle,
            value: l10n.settingsFactsServersValue,
          ),
          _FactRow(
            icon: Icons.storage_outlined,
            title: l10n.settingsFactsStoredTitle,
            value: l10n.settingsFactsStoredValue,
          ),
          _FactRow(
            icon: Icons.info_outline_rounded,
            title: l10n.settingsFactsVersionTitle,
            value: AppVersionResolver.fullVersion,
          ),
          if (_isAndroid)
            FutureBuilder<String?>(
              future: _signature,
              builder: (context, snapshot) {
                final value = snapshot.data;
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                return _FactRow(
                  icon: Icons.fingerprint_rounded,
                  title: l10n.settingsFactsSignatureTitle,
                  value: value != null
                      ? l10n.settingsFactsSignatureValue(value)
                      : waiting
                          ? l10n.settingsFactsSignatureLoading
                          : l10n.settingsFactsSignatureUnavailable,
                  hint: value != null ? l10n.settingsFactsSignatureHint : null,
                );
              },
            ),
          const SizedBox(height: 8),
          Text(
            l10n.settingsFactsNetworkNote,
            style: AppTypography.caption.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.icon,
    required this.title,
    required this.value,
    this.hint,
  });

  final IconData icon;
  final String title;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.labelMedium),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: AppTypography.bodySmall
                      .copyWith(color: palette.textSecondary),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    hint!,
                    style: AppTypography.caption
                        .copyWith(color: palette.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
