import 'package:fetu/core/app/legal_document_links.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../design_system/components/app_collapse.dart';
import '../../../design_system/components/fetu_logo.dart';
import '../../../design_system/components/focus_highlight_box.dart';
import '../../../design_system/layout/app_breakpoints.dart';
import '../../../design_system/theme/app_palette.dart';
import '../../../design_system/typography/app_typography.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../widgets/mode_option_card.dart';

/// Экран выбора режима интерфейса при первом запуске.
///
/// Одна страница без карусели (AGENTS.md, правило 19): выбор
/// «Простой»/«Расширенный» сохраняется через [SettingsController].
class ModeSelectionScreen extends StatelessWidget {
  /// Создаёт экран.
  const ModeSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textPrimary = context.palette.textPrimary;
    final textSecondary = context.palette.textSecondary;

    return RouteEscapeScope(
      child: Scaffold(
        backgroundColor: context.palette.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppBreakpoints.formMaxWidth,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: FocusTraversalGroup(
                  policy: ReadingOrderTraversalPolicy(),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const FetuLogo(size: 76),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.modeSelectionTitle,
                            textAlign: TextAlign.center,
                            style: AppTypography.h3.copyWith(
                              color: textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          l10n.modeSelectionSubtitle,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppStaggeredReveal(
                        index: 0,
                        offset: const Offset(0, 0.06),
                        child: ModeOptionCard(
                          mode: UiExperienceMode.simple,
                          selected: false,
                          autofocus: true,
                          onTap: () => context
                              .read<SettingsController>()
                              .setMode(UiExperienceMode.simple),
                        ),
                      ),
                      AppStaggeredReveal(
                        index: 1,
                        offset: const Offset(0, 0.06),
                        child: ModeOptionCard(
                          mode: UiExperienceMode.advanced,
                          selected: false,
                          onTap: () => context
                              .read<SettingsController>()
                              .setMode(UiExperienceMode.advanced),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          l10n.modeSelectionHint,
                          style: AppTypography.caption.copyWith(
                            color: textSecondary.withOpacity(0.8),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const LegalDocumentLinks(showTerms: true),
                    ],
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
