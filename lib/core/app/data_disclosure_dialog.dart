import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
import '../../design_system/theme/app_component_themes.dart';
import '../../l10n/l10n.dart';
import '../di/sl.dart';
import '../storage/data_disclosure_preferences.dart';
import 'legal_document_links.dart';

final _openPrompts = <NavigatorState>{};

/// Объясняет назначение VPN перед первым подключением на Android.
Future<bool> confirmAndroidVpnDisclosure(BuildContext context) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? confirmDataDisclosure(context, DataDisclosure.vpn)
        : Future.value(true);

/// Показывает пояснение перед действием. Для внешней ссылки [details]
/// сохраняет отдельное подтверждение источника даже после принятия пояснения.
Future<bool> confirmDataDisclosure(
  BuildContext context,
  DataDisclosure disclosure, {
  String? title,
  String? confirmLabel,
  List<Widget> details = const [],
}) async {
  if (!context.mounted) return false;
  final preferences = sl.isRegistered<DataDisclosurePreferences>()
      ? sl<DataDisclosurePreferences>()
      : null;
  final showDisclosure =
      preferences != null && !preferences.isAccepted(disclosure);
  if (!showDisclosure && details.isEmpty) return true;

  final navigator = Navigator.of(context, rootNavigator: true);
  if (!_openPrompts.add(navigator)) return false;
  final l10n = context.l10n;
  final (heading, body, action, icon) = switch (disclosure) {
    DataDisclosure.subscription => (
        l10n.subscriptionDisclosureTitle,
        l10n.subscriptionDisclosureBody,
        l10n.subscriptionDisclosureConfirm,
        Icons.link_rounded,
      ),
    DataDisclosure.vpn => (
        l10n.vpnDisclosureTitle,
        l10n.vpnDisclosureBody,
        l10n.vpnDisclosureConfirm,
        Icons.shield_outlined,
      ),
  };
  try {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.overlay,
      builder: (dialogContext) => _DisclosureDialogView(
        icon: icon,
        title: title ?? heading,
        body: body,
        cancelLabel: l10n.actionCancel,
        confirmLabel: confirmLabel ?? action,
        showDisclosure: showDisclosure,
        details: details,
        onCancel: () => Navigator.of(dialogContext).pop(false),
        onConfirm: () => Navigator.of(dialogContext).pop(true),
      ),
    );
    if (confirmed != true) return false;
    if (showDisclosure) await preferences.accept(disclosure);
    return context.mounted;
  } finally {
    _openPrompts.remove(navigator);
  }
}

class _DisclosureDialogView extends StatelessWidget {
  const _DisclosureDialogView({
    required this.icon,
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.showDisclosure,
    required this.details,
    required this.onCancel,
    required this.onConfirm,
  });

  final IconData icon;
  final String title;
  final String body;
  final String cancelLabel;
  final String confirmLabel;
  final bool showDisclosure;
  final List<Widget> details;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = context.palette;
    final brand = AppColors.brandFor(brightness);
    final badgeBg =
        isDark ? AppColors.brandContainerDark : AppColors.brandContainerLight;

    return AlertDialog(
      scrollable: true,
      backgroundColor: palette.surface,
      surfaceTintColor: AppColors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 460),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppComponentThemes.dialogRadius),
        side: BorderSide(color: palette.border),
      ),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
      contentPadding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        showDisclosure ? 10 : 20,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: brand.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, size: 22, color: brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: AppTypography.h3.copyWith(
                color: palette.textPrimary,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...details,
          if (showDisclosure) ...[
            if (details.isNotEmpty) const SizedBox(height: 12),
            Text(
              body,
              style: AppTypography.bodyMedium.copyWith(
                color: palette.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 4),
            const LegalDocumentLinks(compact: true),
          ],
        ],
      ),
      actions: [
        _DisclosureActions(
          cancelLabel: cancelLabel,
          confirmLabel: confirmLabel,
          onCancel: onCancel,
          onConfirm: onConfirm,
        ),
      ],
    );
  }
}

class _DisclosureActions extends StatelessWidget {
  const _DisclosureActions({
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final palette = context.palette;
    final brand = AppColors.brandFor(brightness);
    final radius = BorderRadius.circular(14);
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    final cancelButton = FocusHighlightBox(
      borderRadius: radius,
      child: OutlinedButton(
        autofocus: true,
        style: OutlinedButton.styleFrom(
          backgroundColor:
              palette.surfaceVariant.withValues(alpha: isDark ? 0.55 : 0.75),
          foregroundColor: palette.textPrimary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ).copyWith(
          // На сенсорных экранах и мыши не рисуем зелёную рамку при автофокусе;
          // на TV и клавиатуре фокус показывает FocusHighlightBox.
          side: WidgetStatePropertyAll(BorderSide(color: palette.border)),
        ),
        onPressed: onCancel,
        child: Text(cancelLabel, textAlign: TextAlign.center),
      ),
    );

    final confirmButton = FocusHighlightBox(
      borderRadius: radius,
      borderColor: palette.textPrimary,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: AppColors.onBrandFor(brightness),
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: AppTypography.labelMedium.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ).copyWith(
          side: const WidgetStatePropertyAll(BorderSide.none),
        ),
        onPressed: onConfirm,
        child: Text(confirmLabel, textAlign: TextAlign.center),
      ),
    );

    final dialogInnerWidth = MediaQuery.sizeOf(context).width - 84;
    final stack = dialogInnerWidth < 260 || textScale > 1.35;
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          confirmButton,
          const SizedBox(height: 10),
          cancelButton,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelButton),
        const SizedBox(width: 10),
        Expanded(child: confirmButton),
      ],
    );
  }
}
