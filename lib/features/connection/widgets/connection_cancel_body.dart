import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_action_pill.dart';
import 'home_header_geometry.dart';

/// Тело карточки для состояния подготовки/подключения с кнопкой «Отмена».
///
/// Размещается в одну аккуратную строку (подсказка слева, компактная кнопка
/// отмены справа) с верхним запасом под бейдж статуса и нижним под полосу
/// шаблонов. На узком экране с крупным шрифтом перестраивается в две строки.
class ConnectionCancelBody extends StatelessWidget {
  /// Создаёт тело с подписью этапа и кнопкой отмены.
  const ConnectionCancelBody({
    super.key,
    required this.hintText,
    required this.onCancel,
    this.extraBottom = 0,
  });

  /// Подпись текущего этапа («Подключаемся…», «Готовим подключение»).
  final String hintText;

  /// Отмена подключения; `null` — кнопка недоступна.
  final VoidCallback? onCancel;

  /// Дополнительный нижний отступ над врезанной полосой шаблонов.
  final double extraBottom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final topPad = HomeHeaderGeometry.notchClearanceFor(context);
    final scale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
      1.0,
      2.2,
    );
    final pill = ConnectionErrorActionPill(
      key: const Key('status_cancel_connecting'),
      label: l10n.actionCancel,
      icon: Icons.close_rounded,
      semanticLabel: l10n.actionCancel,
      onPressed: onCancel,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compactStack = constraints.maxWidth < 280 || scale > 1.2;
        final hint = Row(
          mainAxisSize: compactStack ? MainAxisSize.min : MainAxisSize.max,
          mainAxisAlignment:
              compactStack ? MainAxisAlignment.center : MainAxisAlignment.start,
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
                maxLines: compactStack ? 1 : 2,
                textAlign: compactStack ? TextAlign.center : TextAlign.start,
                style: AppTypography.bodySmall.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            14,
            topPad,
            12,
            (extraBottom > 0 ? 2 : 4) + extraBottom,
          ),
          child: compactStack
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    hint,
                    const SizedBox(height: 2),
                    pill,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: hint),
                    const SizedBox(width: 10),
                    pill,
                  ],
                ),
        );
      },
    );
  }
}
