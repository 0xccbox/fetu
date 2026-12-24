import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';

/// Компактная капсула-фильтр для шторки DNS.
///
/// Выбранная — сплошная брендовая, остальные — спокойная серая заливка без
/// рамок. Сенсорная зона остаётся 48 dp за счёт [ChoiceChip].
class DnsFilterChip extends StatelessWidget {
  /// Создаёт капсулу с надписью [label].
  const DnsFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  /// Надпись капсулы.
  final String label;

  /// Выбрана ли капсула.
  final bool selected;

  /// Обработчик нажатия.
  final VoidCallback onTap;

  /// Получить ли фокус при первом показе (для выбранного фильтра).
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final brand = AppColors.brandFor(brightness);
    return FocusHighlightBox(
      borderRadius: BorderRadius.circular(999),
      child: ChoiceChip(
        autofocus: autofocus,
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.caption.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected
                ? AppColors.onBrandFor(brightness)
                : context.palette.textSecondary,
          ),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: brand,
        backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: brightness == Brightness.dark ? 0.35 : 0.6,
        ),
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(999)),
        ),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
