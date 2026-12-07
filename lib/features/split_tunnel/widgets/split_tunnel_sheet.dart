import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import 'split_tunnel_body.dart';

/// Открывает полноразмерную нижнюю шторку списков и сайтов маршрутизации.
Future<void> showSplitTunnelSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const SplitTunnelSheet(),
  );
}

/// Шторка маршрутизации (тонкий оркестратор над [SplitTunnelBody]).
class SplitTunnelSheet extends StatelessWidget {
  /// Создаёт шторку сплит-туннеля.
  const SplitTunnelSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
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
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.settingsSplitTitle,
                      style: AppTypography.h3
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SplitTunnelBody(
                  scrollController: scrollController,
                  bottomPadding: 32 + viewInsetsBottom,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
