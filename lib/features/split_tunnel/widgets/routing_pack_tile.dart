import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../models/routing_pack.dart';
import 'rule_l10n.dart';

/// Строка-переключатель готового списка (провайдера или каталога).
///
/// Название, короткое пояснение и тумблер: серая в покое, зелёная, когда
/// список включён. Какие списки показывать, решает экран по режиму.
class RoutingPackTile extends StatelessWidget {
  /// Создаёт строку списка.
  const RoutingPackTile({
    super.key,
    required this.pack,
    required this.enabled,
    this.effectiveInMode = true,
    required this.onChanged,
  });

  /// Отображаемый пакет.
  final RoutingPack pack;

  /// Включён ли тумблер пакета.
  final bool enabled;

  /// Действует ли список в текущем режиме (иначе приглушён и недоступен).
  final bool effectiveInMode;

  /// Обработчик переключения тумблера.
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final desc = pack.localizedDescription(l10n);
    final count = pack.inlineRules.length;
    // У списка с инлайн-правилами показываем число сайтов: видно, что внутри.
    final details = [
      if (desc.isNotEmpty) desc,
      if (count > 0) l10n.presetDomainsSuffix(count),
    ].join(' · ');
    return Opacity(
      opacity: effectiveInMode ? 1.0 : 0.55,
      child: PopoverTile.toggle(
        icon: pack._icon,
        title: pack.localizedTitle(l10n),
        hint: effectiveInMode
            ? (details.isEmpty ? null : details)
            : l10n.routingPackInactive,
        value: enabled,
        onChanged: effectiveInMode ? onChanged : null,
      ),
    );
  }
}

/// Иконка списка по его категории.
extension _PackUi on RoutingPack {
  IconData get _icon => switch (category) {
        RoutingPackCategory.regionalDirect => Icons.public_rounded,
        RoutingPackCategory.unblockProxy => Icons.vpn_lock_rounded,
        RoutingPackCategory.globalService => Icons.apps_rounded,
        RoutingPackCategory.privacyBlock => Icons.gpp_good_rounded,
      };
}
