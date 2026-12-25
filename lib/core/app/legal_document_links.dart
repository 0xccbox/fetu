import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design_system/design_system.dart';
import '../../l10n/l10n.dart';
import '../constants/app_constants.dart';

/// Открывает документы Fetu в браузере из онбординга и пояснений.
class LegalDocumentLinks extends StatefulWidget {
  /// Создаёт ссылки на политику и, если нужно, условия использования.
  const LegalDocumentLinks({
    super.key,
    this.showTerms = false,
    this.compact = false,
  });

  /// Показывает ссылку на условия использования рядом с политикой.
  final bool showTerms;

  /// Выравнивает ссылку по краю основного текста с иконкой внешнего перехода.
  final bool compact;

  @override
  State<LegalDocumentLinks> createState() => _LegalDocumentLinksState();
}

class _LegalDocumentLinksState extends State<LegalDocumentLinks> {
  bool _linkUnavailable = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final brightness = Theme.of(context).brightness;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: widget.showTerms
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment:
              widget.showTerms ? WrapAlignment.center : WrapAlignment.start,
          children: [
            if (widget.showTerms)
              _link(l10n.aboutTermsTitle, AppConstants.termsUrl, brightness),
            _link(
              l10n.aboutPrivacyTitle,
              AppConstants.privacyPolicyUrl,
              brightness,
            ),
          ],
        ),
        if (_linkUnavailable)
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.legalLinkUnavailable,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.errorFor(brightness),
              ),
            ),
          ),
      ],
    );
  }

  Widget _link(String label, String url, Brightness brightness) {
    final brand = AppColors.brandFor(brightness);
    return TextButton(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: widget.compact
            ? const EdgeInsets.symmetric(horizontal: 2, vertical: 8)
            : null,
        alignment: widget.compact ? AlignmentDirectional.centerStart : null,
        foregroundColor: brand,
        textStyle: widget.compact
            ? AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w500)
            : null,
      ),
      onPressed: () async {
        var opened = false;
        try {
          opened = await launchUrl(
            Uri.parse(url),
            mode: LaunchMode.externalApplication,
          );
        } on Exception {
          // На некоторых устройствах нет браузера для открытия HTTPS.
        }
        if (mounted) setState(() => _linkUnavailable = !opened);
      },
      child: widget.compact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(label)),
                const SizedBox(width: 6),
                Icon(Icons.open_in_new_rounded, size: 15, color: brand),
              ],
            )
          : Text(label),
    );
  }
}
