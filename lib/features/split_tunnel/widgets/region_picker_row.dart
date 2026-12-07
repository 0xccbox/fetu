import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/split_tunnel_constants.dart';
import '../../../../design_system/design_system.dart';
import '../../settings/widgets/settings_card.dart';
import '../../settings/widgets/settings_popover_row.dart';
import 'rule_l10n.dart';

/// Ряд «Ваша страна»: капсула со страной, по тапу — мини-окно выбора.
///
/// Страна определяет, какие местные сайты и банки идут напрямую.
class RegionPickerRow extends StatelessWidget {
  /// Создаёт ряд выбора страны.
  const RegionPickerRow({
    super.key,
    required this.regionCode,
    required this.onChanged,
  });

  /// Текущий код региона.
  final String regionCode;

  /// Вызывается при выборе другой страны.
  final ValueChanged<String> onChanged;

  /// Мини-окно со списком стран; выбор применяется сразу.
  Future<void> _open(BuildContext anchor) {
    final l10n = AppLocalizations.of(anchor)!;
    const codes = SplitTunnelConstants.supportedRegionCodes;
    return showAnchoredPopover<void>(
      anchor,
      title: l10n.routingRegionLabel,
      estimatedHeight: PopoverMetrics.estimateHeight(codes.length),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < codes.length; i++)
            PopoverTile.option(
              icon: Icons.location_on_outlined,
              title: codes[i].regionLabel(l10n),
              checked: codes[i] == regionCode,
              autofocus: codes[i] == regionCode,
              cascadeIndex: i,
              onTap: () {
                if (codes[i] != regionCode) onChanged(codes[i]);
                Navigator.pop(context);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SettingsCard(
      child: SettingsPopoverRow(
        icon: Icons.location_on_outlined,
        title: l10n.routingRegionLabel,
        valueLabel: regionCode.regionLabel(l10n),
        onOpen: _open,
      ),
    );
  }
}
