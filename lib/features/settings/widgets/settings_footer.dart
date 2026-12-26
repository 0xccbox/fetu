import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/protocol_constants.dart';
import '../../../../core/platform/app_signature_channel.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/server_node.dart';
import 'about_link_launcher.dart';

/// Компактный нижний колонтитул экрана настроек.
///
/// Собирает в одном тихом месте без лишней карточки: версию приложения и ядра
/// (без дублирования выше), мелкие юридические ссылки и скрытые по умолчанию
/// технические подробности (протоколы и отпечаток APK на Android).
class SettingsFooter extends StatefulWidget {
  /// Создаёт нижний колонтитул.
  const SettingsFooter({super.key});

  @override
  State<SettingsFooter> createState() => _SettingsFooterState();
}

class _SettingsFooterState extends State<SettingsFooter> {
  late final bool _isAndroid = !kIsWeb && Platform.isAndroid;
  bool _techExpanded = false;
  Future<String?>? _signatureFuture;

  void _toggleTech() {
    setState(() {
      _techExpanded = !_techExpanded;
      if (_techExpanded && _isAndroid) {
        _signatureFuture ??= androidSigningCertificateSha256();
      }
    });
  }

  Future<void> _copySignature(String value) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(message: l10n.settingsSignatureCopied),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appVersion = AppVersionResolver.fullVersion;
    final coreLine =
        '${AppConstants.appName} $appVersion · ' // l10n:ignore: бренд и версия
        '${ProtocolConstants.singBoxDisplayName} ' // l10n:ignore: имя ядра
        '${ProtocolConstants.singBoxVersion}'; // l10n:ignore: версия ядра
    final protocols = ProtocolConstants.supportedProtocols
        .map((protocol) => protocol.shortLabel)
        .join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              coreLine,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                color: palette.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            runSpacing: 0,
            children: [
              _FooterLink(
                label: l10n.aboutTermsTitle,
                onTap: () => openExternalHttps(AppConstants.termsUrl),
              ),
              _FooterLink(
                label: l10n.aboutPrivacyTitle,
                onTap: () => openExternalHttps(AppConstants.privacyPolicyUrl),
              ),
              _FooterLink(
                label: l10n.aboutLicensesTitle,
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appNameFull,
                  applicationVersion: appVersion,
                ),
              ),
            ],
          ),
          _FooterDisclosureToggle(
            label: l10n.aboutTechnicalTitle,
            expanded: _techExpanded,
            onTap: _toggleTech,
          ),
          AppCollapse(
            expanded: _techExpanded,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.surfaceVariant.withValues(
                  alpha: isDark ? 0.35 : 0.65,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.settingsAboutProtocolsTitle,
                    style: AppTypography.caption.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    protocols,
                    style: AppTypography.caption.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  if (_isAndroid) ...[
                    const SizedBox(height: 10),
                    _AndroidSignatureBlock(
                      future: _signatureFuture,
                      onCopy: _copySignature,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      link: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          focusColor: AppColors.transparent,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTypography.caption.copyWith(
                    color: palette.textSecondary,
                    decoration: TextDecoration.underline,
                    decorationColor: palette.textSecondary.withValues(
                      alpha: 0.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterDisclosureToggle extends StatelessWidget {
  const _FooterDisclosureToggle({
    required this.label,
    required this.expanded,
    required this.onTap,
  });

  final String label;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      expanded: expanded,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          focusColor: AppColors.transparent,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: AppMotion.resolve(context, AppMotion.medium),
                    curve: AppMotion.emphasizedCurve,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: palette.textSecondary,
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

class _AndroidSignatureBlock extends StatelessWidget {
  const _AndroidSignatureBlock({
    required this.future,
    required this.onCopy,
  });

  final Future<String?>? future;
  final ValueChanged<String> onCopy;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;

    return FutureBuilder<String?>(
      future: future,
      builder: (context, snapshot) {
        final value = snapshot.data;
        final waiting = snapshot.connectionState == ConnectionState.waiting;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsFactsSignatureTitle,
                    style: AppTypography.caption.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (value != null)
                  FocusHighlightBox(
                    borderRadius: BorderRadius.circular(24),
                    child: IconButton(
                      style: const ButtonStyle(
                        side: WidgetStatePropertyAll(BorderSide.none),
                      ),
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                      tooltip: l10n.settingsSignatureCopyTooltip,
                      onPressed: () =>
                          unawaited(Future.sync(() => onCopy(value))),
                    ),
                  ),
              ],
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                value != null
                    ? l10n.settingsFactsSignatureValue(value)
                    : waiting
                        ? l10n.settingsFactsSignatureLoading
                        : l10n.settingsFactsSignatureUnavailable,
                style: AppTypography.monoSmall.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ),
            if (value != null) ...[
              const SizedBox(height: 3),
              Text(
                l10n.settingsFactsSignatureHint,
                style: AppTypography.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
