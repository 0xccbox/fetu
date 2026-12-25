import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/server_name.dart';
import '../../subscription/widgets/server_location.dart' show CountryFlag;
import '../models/connection_state.dart' as vpn;
import '../models/server_node.dart';

/// Шапка экрана «Маршрут защиты»: состояние соединения и выбранный сервер.
///
/// Оформлена в стиле карточки статуса на главном экране: мягкая брендовая
/// рамка при защите, нейтральная — без неё, красная — при ошибке.
class ProtectionRouteHeader extends StatelessWidget {
  /// Создаёт шапку для текущего состояния туннеля и узла [node].
  const ProtectionRouteHeader({
    super.key,
    required this.state,
    required this.node,
    required this.switching,
    required this.preparing,
  });

  /// Состояние туннеля.
  final vpn.ConnectionState state;

  /// Активный сервер (null — подключения нет).
  final ServerNode? node;

  /// Идёт live-переключение сервера или канала.
  final bool switching;

  /// Идёт подготовка подключения до запуска туннеля.
  final bool preparing;

  bool get _protected => state == vpn.ConnectionState.connected && !switching;

  bool get _busy =>
      switching ||
      preparing ||
      state == vpn.ConnectionState.connecting ||
      state == vpn.ConnectionState.disconnecting;

  String _serverName() {
    final current = node;
    if (current == null) return '';
    final cleared = stripLeadingFlags(current.name);
    if (cleared.isNotEmpty) return cleared;
    if (current.countryCode.isNotEmpty) return current.countryCode;
    return current.id;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final brightness = theme.brightness;
    final brand = AppColors.brandFor(brightness);
    final error = AppColors.errorFor(brightness);

    final tone = state == vpn.ConnectionState.error
        ? error
        : (_protected || _busy)
            ? brand
            : scheme.onSurfaceVariant;

    final (icon, label) = switch (state) {
      vpn.ConnectionState.connected => (
          switching ? Icons.sync_rounded : Icons.verified_user_rounded,
          switching ? l10n.homeStatusSwitching : l10n.homeStatusProtected,
        ),
      vpn.ConnectionState.connecting => (
          Icons.sync_rounded,
          l10n.statusConnecting,
        ),
      vpn.ConnectionState.disconnecting => (
          Icons.sync_rounded,
          l10n.statusDisconnecting,
        ),
      vpn.ConnectionState.error => (
          Icons.gpp_maybe_rounded,
          l10n.statusError,
        ),
      vpn.ConnectionState.disconnected => (
          preparing ? Icons.sync_rounded : Icons.shield_outlined,
          preparing ? l10n.statusConnecting : l10n.homeStatusOff,
        ),
    };

    final subtitle = _protected
        ? l10n.routeSubtitleProtected
        : _busy
            ? l10n.routeSubtitleBusy
            : l10n.routeSubtitleInactive;

    final borderColor = _protected
        ? brand.withValues(alpha: brightness == Brightness.dark ? 0.55 : 0.6)
        : state == vpn.ConnectionState.error
            ? error.withValues(alpha: 0.5)
            : palette.border;

    final fillColor = _protected
        ? brand.withValues(alpha: brightness == Brightness.dark ? 0.10 : 0.06)
        : palette.surface;

    final current = node;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: _protected ? 1.2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: tone.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: tone),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: AppTypography.labelMedium.copyWith(
                    color: tone,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (current != null)
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: CountryFlag(
                    country: current.countryCode,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _serverName(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.h4.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        current.protocol.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.monoSmall.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  Icons.dns_outlined,
                  size: 20,
                  color: palette.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.routeServerNone,
                    style: AppTypography.labelLarge.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: AppTypography.bodySmall.copyWith(
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
