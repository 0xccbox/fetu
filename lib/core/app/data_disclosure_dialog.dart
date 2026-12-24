import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/design_system.dart';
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
  final (heading, body, action) = switch (disclosure) {
    DataDisclosure.subscription => (
        l10n.subscriptionDisclosureTitle,
        l10n.subscriptionDisclosureBody,
        l10n.subscriptionDisclosureConfirm,
      ),
    DataDisclosure.vpn => (
        l10n.vpnDisclosureTitle,
        l10n.vpnDisclosureBody,
        l10n.vpnDisclosureConfirm,
      ),
  };
  try {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(title ?? heading, style: AppTypography.h3),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...details,
            if (showDisclosure) ...[
              if (details.isNotEmpty) const SizedBox(height: 12),
              Text(body, style: AppTypography.bodyMedium),
              const LegalDocumentLinks(),
            ],
          ],
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel ?? action),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
    if (showDisclosure) await preferences.accept(disclosure);
    return context.mounted;
  } finally {
    _openPrompts.remove(navigator);
  }
}
