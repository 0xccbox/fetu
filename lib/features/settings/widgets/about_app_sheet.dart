import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/app_update_controller.dart';
import '../services/app_update_checker.dart';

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

/// Содержимое информационной шторки приложения.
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

    return SafeArea(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleScrollKey,
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.only(bottom: 20),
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
              _InfoRow(
                title: l10n.settingsAboutCoreTitle,
                value: 'sing-box 1.12',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              _InfoRow(
                title: l10n.settingsAboutProtocolsTitle,
                value: 'HY2 · AWG · Reality · Naive',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              _InfoRow(
                title: l10n.settingsAboutArchitectureTitle,
                value: 'Zero-Drop Live Reload & LKG',
                textPrimary: textPrimary,
                textSecondary: textSecondary,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Text(
                  l10n.settingsAboutDetails,
                  style: AppTypography.caption.copyWith(
                    color: textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
              _UpdateSection(controller: updateController),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    autofocus: true,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.commonClose),
                  ),
                ),
              ),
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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.bodySmall.copyWith(
                color: textSecondary,
              ),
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

class _UpdateSection extends StatelessWidget {
  const _UpdateSection({required this.controller});

  final AppUpdateController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final errorColor = AppColors.errorFor(theme.brightness);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final result = controller.result;
        final checking = controller.isChecking;
        final (statusText, statusColor) = switch (result.status) {
          AppUpdateStatus.idle => (null, context.palette.textSecondary),
          AppUpdateStatus.checking => (
              l10n.settingsUpdateChecking,
              context.palette.textSecondary,
            ),
          AppUpdateStatus.upToDate => (l10n.settingsUpdateUpToDate, brand),
          AppUpdateStatus.available => (
              l10n.settingsUpdateAvailable(result.latestVersion ?? ''),
              brand,
            ),
          AppUpdateStatus.error => (l10n.settingsUpdateError, errorColor),
        };
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (statusText != null) ...[
                Text(
                  statusText,
                  style: AppTypography.caption.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: checking ? null : controller.checkNow,
                      icon: checking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.system_update_outlined, size: 18),
                      label: Text(l10n.settingsUpdateCheckButton),
                    ),
                  ),
                  if (result.status == AppUpdateStatus.available)
                    SizedBox(
                      height: 48,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          final uri = Uri.tryParse(
                            result.releaseUrl ??
                                AppConstants.latestReleaseWebUrl,
                          );
                          if (uri != null && uri.scheme == 'https') {
                            launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: Text(l10n.settingsUpdateDownload),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
