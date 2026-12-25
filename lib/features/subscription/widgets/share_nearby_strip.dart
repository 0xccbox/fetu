/// Тонкая плашка «Найдено устройство рядом» для формы добавления подписки.
///
/// Не создаёт шума, пока в домашней сети нет открытых экранов Fetu.
library;

import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import '../services/lan_share_discovery.dart';
import 'share_device_icon.dart';

/// Автоматически слушает домашнюю сеть и показывает карточку при обнаружении устройства.
class ShareNearbyStrip extends StatefulWidget {
  /// Создаёт полосу автопоиска.
  const ShareNearbyStrip({
    super.key,
    required this.onDeviceTap,
    this.roleFilter,
  });

  /// Вызывается при нажатии на найденное устройство.
  final ValueChanged<NearbyShareDevice> onDeviceTap;

  /// Показывать только устройства указанной роли (null — любые).
  final ShareDeviceRole? roleFilter;

  @override
  State<ShareNearbyStrip> createState() => _ShareNearbyStripState();
}

class _ShareNearbyStripState extends State<ShareNearbyStrip> {
  late final LanShareDiscovery _discovery = LanShareDiscovery(
    roleFilter: widget.roleFilter,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_discovery.startListening());
  }

  @override
  void dispose() {
    unawaited(_discovery.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedSize(
      duration: AppMotion.fast,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: ValueListenableBuilder<List<NearbyShareDevice>>(
        valueListenable: _discovery.devices,
        builder: (context, devices, _) {
          if (devices.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final device in devices.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: FocusHighlightBox(
                      borderRadius: BorderRadius.circular(14),
                      child: Material(
                        color: brand.withValues(alpha: 0.09),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side:
                              BorderSide(color: brand.withValues(alpha: 0.45)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => widget.onDeviceTap(device),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    shareDeviceIcon(device.kind),
                                    size: 20,
                                    color: brand,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          l10n.subShareNearbyFound(
                                            device.name.isEmpty
                                                ? shareDeviceDefaultName(
                                                    l10n,
                                                    device.kind,
                                                  )
                                                : device.name,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.labelMedium
                                              .copyWith(color: brand),
                                        ),
                                        Text(
                                          device.role == ShareDeviceRole.receive
                                              ? l10n.subShareNearbySendAction
                                              : l10n
                                                  .subShareNearbyReceiveAction,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.caption.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Transform.flip(
                                    flipX: isRtl,
                                    child: Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: brand,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
