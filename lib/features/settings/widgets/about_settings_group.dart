import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/protocol_constants.dart';
import '../../../../core/utils/app_version.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/server_node.dart';
import '../controllers/app_update_controller.dart';
import 'about_link_launcher.dart';
import 'about_update_section.dart';
import 'app_privacy_facts_content.dart';
import 'settings_card.dart';
import 'settings_expandable_tile.dart';
import 'settings_group.dart';
import 'settings_row.dart';

/// Группа «О приложении»: раскрывается на месте, как остальные настройки.
///
/// Внутри — обновления, «Что видит Fetu», документы и технические сведения.
/// Никаких отдельных шторок: пользователь остаётся в общем списке настроек.
class SettingsAboutGroup extends StatefulWidget {
  /// Создаёт группу; [divider] разделяет строки внутри.
  const SettingsAboutGroup({super.key, required this.divider});

  /// Разделитель между строками группы.
  final Widget divider;

  @override
  State<SettingsAboutGroup> createState() => _SettingsAboutGroupState();
}

class _SettingsAboutGroupState extends State<SettingsAboutGroup> {
  AppUpdateController? _ownedUpdateController;

  AppUpdateController _resolveUpdateController(BuildContext context) {
    try {
      return context.watch<AppUpdateController>();
    } catch (_) {
      // В изолированной сборке/тесте контроллер обновлений может не входить
      // в дерево провайдеров — создаём собственный и освобождаем при уходе.
      return _ownedUpdateController ??= AppUpdateController();
    }
  }

  @override
  void dispose() {
    _ownedUpdateController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final updateController = _resolveUpdateController(context);
    final version = AppVersionResolver.version;

    return SettingsGroup(
      icon: Icons.info_outline_rounded,
      title: l10n.settingsSectionAbout,
      summary: 'Fetu · v$version', // l10n:ignore: бренд и версия
      divider: widget.divider,
      rows: [
        AboutUpdateSection(
          controller: updateController,
          divider: widget.divider,
        ),
        SettingsExpandableTile(
          leading: const SettingsIconBadge(icon: Icons.fact_check_outlined),
          title: l10n.settingsFactsTitle,
          subtitle: l10n.settingsFactsSubtitle,
          children: const [AppPrivacyFactsContent()],
        ),
        SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.description_outlined),
          title: l10n.aboutTermsTitle,
          onTap: () => openExternalHttps(AppConstants.termsUrl),
        ),
        SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.shield_outlined),
          title: l10n.aboutPrivacyTitle,
          onTap: () => openExternalHttps(AppConstants.privacyPolicyUrl),
        ),
        SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.code_rounded),
          title: l10n.aboutLicensesTitle,
          onTap: () => showLicensePage(
            context: context,
            applicationName: l10n.appNameFull,
            applicationVersion: AppVersionResolver.fullVersion,
          ),
        ),
        SettingsExpandableTile(
          leading: const SettingsIconBadge(icon: Icons.memory_rounded),
          title: l10n.aboutTechnicalTitle,
          subtitle: l10n.aboutTechnicalSubtitle,
          children: const [_AboutTechnicalDetails()],
        ),
      ],
    );
  }
}

class _AboutTechnicalDetails extends StatelessWidget {
  const _AboutTechnicalDetails();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final protocols = ProtocolConstants.supportedProtocols
        .map((protocol) => protocol.shortLabel)
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AboutInfoRow(
            title: l10n.settingsAboutCoreTitle,
            value: '${ProtocolConstants.singBoxDisplayName} '
                '${ProtocolConstants.singBoxVersion}',
          ),
          const SizedBox(height: 10),
          _AboutInfoRow(
            title: l10n.settingsAboutProtocolsTitle,
            value: protocols,
          ),
        ],
      ),
    );
  }
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.caption.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTypography.bodySmall.copyWith(
            color: palette.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
