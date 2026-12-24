import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../subscription/controllers/providers_controller.dart';
import '../../subscription/widgets/subscription_last_updated_text.dart';
import '../controllers/settings_controller.dart';
import '../models/subscription_auto_update_interval.dart';

/// Короткая метка интервала автообновления для капсулы в настройках.
String subscriptionAutoUpdateShortLabel(
  AppLocalizations l10n,
  SubscriptionAutoUpdateInterval interval,
) =>
    switch (interval) {
      SubscriptionAutoUpdateInterval.auto => l10n.subAutoUpdateAutoShort,
      SubscriptionAutoUpdateInterval.off => l10n.subAutoUpdateOffShort,
      SubscriptionAutoUpdateInterval.minutes30 => l10n.subAutoUpdate30mShort,
      SubscriptionAutoUpdateInterval.hours1 => l10n.subAutoUpdate1hShort,
      SubscriptionAutoUpdateInterval.minutes90 => l10n.subAutoUpdate90mShort,
      SubscriptionAutoUpdateInterval.hours2 => l10n.subAutoUpdate2hShort,
      SubscriptionAutoUpdateInterval.hours6 => l10n.subAutoUpdate6hShort,
      SubscriptionAutoUpdateInterval.hours12 => l10n.subAutoUpdate12hShort,
      SubscriptionAutoUpdateInterval.hours24 => l10n.subAutoUpdate24hShort,
    };

/// Открывает мини-окно выбора интервала автообновления подписок рядом с [anchor].
Future<void> showSubscriptionAutoUpdatePopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsSubAutoUpdateTitle,
    subtitle: _latestUpdateSubtitle(anchor, l10n),
    estimatedHeight: PopoverMetrics.estimateHeight(
      SubscriptionAutoUpdateInterval.values.length,
    ),
    builder: (_) => const _AutoUpdateOptions(),
  );
}

String? _latestUpdateSubtitle(BuildContext context, AppLocalizations l10n) {
  ProvidersController? providers;
  try {
    providers = context.read<ProvidersController>();
  } catch (_) {
    return null;
  }
  DateTime? latest;
  for (final controller in providers.all) {
    final updated = controller.lastUpdatedAt;
    if (updated != null && (latest == null || updated.isAfter(latest))) {
      latest = updated;
    }
  }
  if (latest == null) return null;
  return formatSubscriptionUpdatedAgo(l10n, latest, compact: true);
}

/// Варианты интервала автообновления; выбор применяется сразу ко всем подпискам.
class _AutoUpdateOptions extends StatelessWidget {
  const _AutoUpdateOptions();

  static String _title(
    AppLocalizations l10n,
    SubscriptionAutoUpdateInterval interval,
  ) =>
      switch (interval) {
        SubscriptionAutoUpdateInterval.auto => l10n.subAutoUpdateAutoTitle,
        SubscriptionAutoUpdateInterval.off => l10n.subAutoUpdateOffTitle,
        SubscriptionAutoUpdateInterval.minutes30 => l10n.subAutoUpdate30mTitle,
        SubscriptionAutoUpdateInterval.hours1 => l10n.subAutoUpdate1hTitle,
        SubscriptionAutoUpdateInterval.minutes90 => l10n.subAutoUpdate90mTitle,
        SubscriptionAutoUpdateInterval.hours2 => l10n.subAutoUpdate2hTitle,
        SubscriptionAutoUpdateInterval.hours6 => l10n.subAutoUpdate6hTitle,
        SubscriptionAutoUpdateInterval.hours12 => l10n.subAutoUpdate12hTitle,
        SubscriptionAutoUpdateInterval.hours24 => l10n.subAutoUpdate24hTitle,
      };

  static String? _hint(
    AppLocalizations l10n,
    SubscriptionAutoUpdateInterval interval,
  ) =>
      switch (interval) {
        SubscriptionAutoUpdateInterval.auto => l10n.subAutoUpdateAutoHint,
        SubscriptionAutoUpdateInterval.off => l10n.subAutoUpdateOffHint,
        _ => null,
      };

  static IconData _icon(SubscriptionAutoUpdateInterval interval) =>
      switch (interval) {
        SubscriptionAutoUpdateInterval.auto => Icons.auto_awesome_outlined,
        SubscriptionAutoUpdateInterval.off => Icons.sync_disabled_rounded,
        _ => Icons.schedule_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<SettingsController>();
    const options = SubscriptionAutoUpdateInterval.values;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i == 2)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Divider(
                height: 1,
                thickness: 1,
                color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
              ),
            ),
          PopoverTile.option(
            icon: _icon(options[i]),
            title: _title(l10n, options[i]),
            hint: _hint(l10n, options[i]),
            checked: controller.subscriptionAutoUpdate == options[i],
            autofocus: controller.subscriptionAutoUpdate == options[i],
            cascadeIndex: i,
            onTap: () {
              if (controller.subscriptionAutoUpdate != options[i]) {
                controller.setSubscriptionAutoUpdate(options[i]);
              }
              Navigator.pop(context);
            },
          ),
        ],
      ],
    );
  }
}
