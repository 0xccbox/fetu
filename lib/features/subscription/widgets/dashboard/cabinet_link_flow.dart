import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/security/safe_link_policy.dart';
import '../../../../design_system/components/app_notice.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../services/cabinet_link_opener.dart';

/// Открывает ссылку кабинета с защитой пользователя.
///
/// Недопустимая ссылка не открывается вовсе; ссылка на чужой домен сначала
/// показывает диалог с реальным адресом сайта.
Future<void> openCabinetLink(
  BuildContext context,
  String? url, {
  required Iterable<String> trustedHosts,
  CabinetLinkOpener? opener,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final service = opener ?? CabinetLinkOpener();
  final link = service.evaluate(url, trustedHosts: trustedHosts);
  var opened = false;
  if (link != null) {
    final allowed =
        !link.needsConfirmation || await _confirm(context, link) == true;
    if (!allowed) return;
    opened = await service.open(link);
  }
  if (!opened && context.mounted) {
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.subOpenLinkFailed,
        tone: AppNoticeTone.error,
      ),
    );
  }
}

Future<bool?> _confirm(BuildContext context, SafeLink link) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: dialogContext.palette.surface,
      title: Text(l10n.cabinetLinkConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            link.displayHost,
            style: AppTypography.labelMedium
                .copyWith(color: dialogContext.palette.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(l10n.cabinetLinkConfirmBody(link.displayHost)),
          if (link.isInternational) ...[
            const SizedBox(height: 8),
            Text(l10n.cabinetLinkConfirmIdn),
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
          child: Text(l10n.cabinetLinkOpen),
        ),
      ],
    ),
  );
}
