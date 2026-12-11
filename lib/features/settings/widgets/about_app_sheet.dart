import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../features/connection/models/server_node.dart';
import '../../../../features/connection/models/tunnel_core.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';
import 'about_link_launcher.dart';
import 'about_update_section.dart';

/// Открывает нижнюю шторку с информацией о приложении.
Future<void> showAboutAppSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const AboutAppSheet(),
  );
}

/// Содержимое шторки «О приложении»: название и версия, обновления,
/// юридические документы; технические сведения — только в расширенном режиме.
class AboutAppSheet extends StatefulWidget {
  /// Создаёт шторку.
  const AboutAppSheet({super.key});

  @override
  State<AboutAppSheet> createState() => _AboutAppSheetState();
}

class _AboutAppSheetState extends State<AboutAppSheet> {
  final ScrollController _scrollController = ScrollController();
  AppUpdateController? _ownedUpdateController;

  AppUpdateController _resolveUpdateController(BuildContext context) {
    try {
      return context.watch<AppUpdateController>();
    } catch (_) {
      return _ownedUpdateController ??= AppUpdateController();
    }
  }

  bool _isAdvancedMode(BuildContext context) {
    try {
      return context.watch<SettingsController>().mode ==
          UiExperienceMode.advanced;
    } catch (_) {
      return false;
    }
  }

  /// Ядро, которое будет использовано при следующем подключении:
  /// выбор пользователя или умолчание платформы (Windows — shoes).
  TunnelCore _effectiveCore(BuildContext context) {
    try {
      return context.watch<SettingsController>().effectiveTunnelCore;
    } catch (_) {
      return TunnelCore.platformDefault;
    }
  }

  @override
  void dispose() {
    _ownedUpdateController?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  KeyEventResult _handleScrollKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent || !_scrollController.hasClients) {
      return KeyEventResult.ignored;
    }
    const step = 64.0;
    final pos = _scrollController.position;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
        pos.pixels < pos.maxScrollExtent) {
      _scrollController
          .jumpTo((pos.pixels + step).clamp(0.0, pos.maxScrollExtent));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp && pos.pixels > 0) {
      _scrollController
          .jumpTo((pos.pixels - step).clamp(0.0, pos.maxScrollExtent));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;
    final updateController = _resolveUpdateController(context);
    final advanced = _isAdvancedMode(context);
    final core = _effectiveCore(context);

    return SafeArea(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleScrollKey,
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Row(
                  children: [
                    const FetuLogo(size: 46),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.appNameFull,
                              style: AppTypography.h3.copyWith(
                                color: textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            l10n.settingsVersion(
                              AppVersionResolver.fullVersion,
                            ),
                            style: AppTypography.caption.copyWith(
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Divider(
                height: 1,
                indent: 20,
                endIndent: 20,
                color: theme.dividerColor.withOpacity(0.3),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AboutUpdateSection(controller: updateController),
                    const SizedBox(height: 6),
                    PopoverTile.action(
                      icon: Icons.description_outlined,
                      title: l10n.aboutTermsTitle,
                      onTap: () => openExternalHttps(AppConstants.termsUrl),
                    ),
                    PopoverTile.action(
                      icon: Icons.privacy_tip_outlined,
                      title: l10n.aboutPrivacyTitle,
                      onTap: () =>
                          openExternalHttps(AppConstants.privacyPolicyUrl),
                    ),
                    PopoverTile.action(
                      icon: Icons.code_rounded,
                      title: l10n.aboutLicensesTitle,
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: l10n.appNameFull,
                        applicationVersion: AppVersionResolver.fullVersion,
                      ),
                    ),
                  ],
                ),
              ),
              if (advanced) ...[
                const SizedBox(height: 4),
                _InfoRow(
                  title: l10n.settingsAboutCoreTitle,
                  value: '${core.displayName} ${core.version}',
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
                _InfoRow(
                  title: l10n.settingsAboutProtocolsTitle,
                  value: core.capabilities.protocols
                      .map((protocol) => protocol.shortLabel)
                      .join(' · '),
                  textPrimary: textPrimary,
                  textSecondary: textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.title,
    required this.value,
    required this.textPrimary,
    required this.textSecondary,
  });

  final String title;
  final String value;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.bodySmall.copyWith(
                color: textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
