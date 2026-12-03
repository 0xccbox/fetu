import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/services/ux_terminology_translator.dart';
import '../controllers/connection_controller.dart';
import 'connection_button.dart';
import 'connection_status_widget.dart';

/// Верхняя панель подключения: дашборд метрик и круглая кнопка.
class ConnectionPanel extends StatelessWidget {
  /// Создаёт развёрнутую панель главного экрана.
  const ConnectionPanel({
    super.key,
    required this.nodeName,
    this.alignTop = false,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
  });

  /// Имя выбранного или активного узла (для скринридера).
  final String? nodeName;

  /// Выравнивать содержимое сверху в ограниченной по высоте шапке.
  final bool alignTop;

  /// Локализованное действие основной кнопки.
  final String actionLabel;

  /// Иконка основного действия.
  final IconData actionIcon;

  /// Обработчик нажатия основной кнопки.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignTop ? Alignment.topCenter : Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: alignTop
              ? const EdgeInsets.fromLTRB(16, 6, 16, 8)
              : const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ConnectionStatusWidget(),
              SizedBox(height: alignTop ? 10 : 14),
              ConnectionButton(
                label: actionLabel,
                icon: actionIcon,
                nodeName: nodeName,
                onPressed: onAction,
              ),
              const _ConnectionFeedback(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionFeedback extends StatelessWidget {
  const _ConnectionFeedback();

  @override
  Widget build(BuildContext context) {
    final error = context.select((ConnectionController c) => c.errorCode);
    if (error == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Text(
          UxTerminologyTranslator.connectionErrorLabel(l10n, error),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
