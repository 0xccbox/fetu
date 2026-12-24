import 'package:material_ui/material_ui.dart';

import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../models/cabinet_shortcut.dart';
import 'cabinet_ui_support.dart';

/// Кнопки внутри плашки профиля: «Веб-кабинет», «Поддержка», «Устройства».
///
/// Делят строку поровну; иконка над подписью, чтобы три кнопки помещались
/// на узком экране без обрезания текста.
class DashboardShortcutsRow extends StatelessWidget {
  /// Создаёт строку кнопок.
  const DashboardShortcutsRow({
    super.key,
    required this.shortcuts,
    required this.onTap,
  });

  /// Кнопки в порядке показа.
  final List<CabinetShortcut> shortcuts;

  /// Нажатие на кнопку.
  final ValueChanged<CabinetShortcut> onTap;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    if (shortcuts.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        for (var i = 0; i < shortcuts.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _ShortcutButton(
              shortcut: shortcuts[i],
              onTap: () => onTap(shortcuts[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({required this.shortcut, required this.onTap});

  final CabinetShortcut shortcut;
  final VoidCallback onTap;

  static IconData _fallbackIcon(CabinetShortcutKind kind) => switch (kind) {
        CabinetShortcutKind.cabinet => Icons.language_rounded,
        CabinetShortcutKind.support => Icons.headset_mic_outlined,
        CabinetShortcutKind.devices => Icons.devices_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = context.cabinetText(shortcut.label);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusHighlightBox(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: scheme.onSurface.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            focusColor: AppColors.transparent,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      cabinetIcon(
                        shortcut.icon,
                        fallback: _fallbackIcon(shortcut.kind),
                      ),
                      size: 20,
                      color: AppColors.brandFor(theme.brightness),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: AppTypography.labelMedium.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
