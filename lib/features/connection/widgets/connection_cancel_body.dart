import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_action_pill.dart';

/// Тело карточки для состояния подготовки/подключения с кнопкой «Отмена».
///
/// Пока идёт старт или скрытая предпроверка сети, человек раньше смотрел на
/// неактивную иконку без единого способа прервать ожидание. Теперь здесь есть
/// явная капсула с зоной нажатия 48 dp и озвучкой для экранного диктора.
class ConnectionCancelBody extends StatelessWidget {
  /// Создаёт тело с подписью этапа и кнопкой отмены.
  const ConnectionCancelBody({
    super.key,
    required this.hintText,
    required this.onCancel,
  });

  /// Подпись текущего этапа («Подключаемся…», «Готовим подключение»).
  final String hintText;

  /// Отмена подключения; `null` — кнопка недоступна.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_clock_outlined,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: AppAnimatedText(
                  hintText,
                  maxLines: 1,
                  style: AppTypography.bodySmall.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          ConnectionErrorActionPill(
            key: const Key('status_cancel_connecting'),
            label: l10n.actionCancel,
            icon: Icons.close_rounded,
            semanticLabel: l10n.actionCancel,
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}
