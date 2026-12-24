import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import '../constants/app_constants.dart';

/// Открывает документы Fetu в браузере из онбординга и пояснений.
class LegalDocumentLinks extends StatefulWidget {
  /// Создаёт ссылки на политику и, если нужно, условия использования.
  const LegalDocumentLinks({super.key, this.showTerms = false});

  /// Показывает ссылку на условия использования рядом с политикой.
  final bool showTerms;

  @override
  State<LegalDocumentLinks> createState() => _LegalDocumentLinksState();
}

class _LegalDocumentLinksState extends State<LegalDocumentLinks> {
  bool _linkUnavailable = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
              _link(l10n.aboutTermsTitle, AppConstants.termsUrl),
            _link(l10n.aboutPrivacyTitle, AppConstants.privacyPolicyUrl),
          ],
        ),
        if (_linkUnavailable)
          Semantics(
            liveRegion: true,
            child: Text(l10n.legalLinkUnavailable),
          ),
      ],
    );
  }

  Widget _link(String label, String url) => TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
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
        child: Text(label),
      );
}
