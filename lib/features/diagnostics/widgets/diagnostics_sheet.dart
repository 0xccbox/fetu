import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/diagnostics_controller.dart';
import 'diagnostics_body.dart';

/// Открывает нижнюю шторку диагностики сети.
Future<void> showDiagnosticsSheet(BuildContext context) {
  context.read<DiagnosticsController>().refresh();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const DiagnosticsSheet(),
  );
}

/// Нижняя шторка диагностики: заголовок с обновлением и единое [DiagnosticsBody].
class DiagnosticsSheet extends StatelessWidget {
  /// Создаёт шторку диагностики.
  const DiagnosticsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final textPrimary = context.palette.textPrimary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.diagnosticsTitle,
                          style: AppTypography.h3.copyWith(
                            color: textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    FocusHighlightBox(
                      borderRadius: BorderRadius.circular(24),
                      child: IconButton(
                        autofocus: true,
                        focusColor: AppColors.transparent,
                        icon: const Icon(Icons.refresh_rounded),
                        tooltip: l10n.reportRefresh,
                        onPressed:
                            context.read<DiagnosticsController>().refresh,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: theme.dividerColor.withOpacity(0.3),
              ),
              Expanded(
                child: DiagnosticsBody(scrollController: scrollController),
              ),
            ],
          ),
        );
      },
    );
  }
}
