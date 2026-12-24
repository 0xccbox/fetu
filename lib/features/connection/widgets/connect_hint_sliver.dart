import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/controllers/settings_controller.dart';

/// Одноразовая подсказка над списком серверов: тап по серверу = включить/выключить VPN.
///
/// Показывается, пока пользователь ни разу не подключался и не закрыл её.
/// Как только туннель впервые заработал, подсказка гаснет навсегда.
class ConnectHintBanner extends StatelessWidget {
  /// Создаёт карточку подсказки; [connected] — туннель сейчас работает.
  const ConnectHintBanner({
    super.key,
    required this.connected,
    required this.hasServers,
  });

  /// Туннель работает: подсказка выполнила задачу.
  final bool connected;

  /// В списке есть серверы, на которые можно нажать.
  final bool hasServers;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsController>();
    final seen = context.select((SettingsController s) => s.connectHintSeen);
    if (seen) return const SizedBox.shrink();
    if (connected) {
      // Первое успешное подключение — урок усвоен.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => settings.markConnectHintSeen(),
      );
    }
    if (connected || !hasServers) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: _HintCard(onDismiss: settings.markConnectHintSeen),
    );
  }
}

/// Sliver-обёртка над [ConnectHintBanner] с внешними отступами.
class ConnectHintSliver extends StatelessWidget {
  /// Создаёт sliver-подсказку; [connected] — туннель сейчас работает.
  const ConnectHintSliver({
    super.key,
    required this.connected,
    required this.hasServers,
  });

  /// Туннель работает: подсказка выполнила задачу.
  final bool connected;

  /// В списке есть серверы, на которые можно нажать.
  final bool hasServers;

  @override
  Widget build(BuildContext context) {
    final banner = ConnectHintBanner(
      connected: connected,
      hasServers: hasServers,
    );
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: banner,
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: brand.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: brand.withValues(alpha: 0.25)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
          child: Row(
            children: [
              Icon(Icons.touch_app_rounded, color: brand, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.homeConnectHint,
                  style: AppTypography.bodySmall.copyWith(
                    color: theme.colorScheme.onSurface,
                    height: 1.35,
                  ),
                ),
              ),
              TextButton(
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                  foregroundColor: brand,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(l10n.homeConnectHintGotIt),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
