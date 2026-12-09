import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../subscription/models/subscription_dns.dart';
import '../controllers/settings_controller.dart';
import '../models/dns_settings.dart';
import '../models/ui_experience_mode.dart';
import '../services/dns_catalog.dart';
import '../services/dns_l10n.dart';
import '../services/dns_resolution_service.dart';
import 'dns_active_banner.dart';
import 'dns_custom_controls.dart';
import 'dns_provider_card.dart';

/// Открывает нижнюю шторку выбора DNS с каталогом AdGuard DNS KB и резервом.
Future<void> showDnsSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const DnsSettingsSheet(),
  );
}

/// Экран-шторка настройки DNS: живой статус, приоритет с подписками и плашечки.
class DnsSettingsSheet extends StatefulWidget {
  /// Создаёт шторку DNS.
  const DnsSettingsSheet({super.key});

  @override
  State<DnsSettingsSheet> createState() => _DnsSettingsSheetState();
}

class _DnsSettingsSheetState extends State<DnsSettingsSheet> {
  DnsCategory? _selectedCategory;
  String? _editingPresetId;
  final TextEditingController _nextDnsController = TextEditingController();
  final TextEditingController _customUrlController = TextEditingController();
  String? _inputError;
  bool _initializedInputs = false;

  @override
  void dispose() {
    _nextDnsController.dispose();
    _customUrlController.dispose();
    super.dispose();
  }

  SubscriptionDnsConfig? _readSubscriptionDns(
    SettingsController settingsCtrl,
  ) =>
      settingsCtrl.activeSubscriptionDns;

  void _syncControllers(DnsSettings settings) {
    if (_initializedInputs) return;
    _initializedInputs = true;
    _nextDnsController.text = settings.nextDnsProfileId ?? '';
    _customUrlController.text = settings.customAddress ?? '';
  }

  Future<void> _selectPreset(
    SettingsController settingsCtrl,
    DnsPreset preset,
    bool hasSubDns,
  ) async {
    setState(() {
      _inputError = null;
      _editingPresetId =
          (preset.requiresProfileId || preset.isCustom) ? preset.id : null;
    });
    if (preset.requiresProfileId &&
        DnsCatalog.nextDnsEndpoint(settingsCtrl.dnsSettings.nextDnsProfileId) ==
            null) {
      return;
    }
    if (preset.isCustom) {
      final saved =
          DnsEndpoint.tryParse(settingsCtrl.dnsSettings.customAddress ?? '');
      if (saved == null) return;
      if (!settingsCtrl.effectiveTunnelCore.capabilities
          .supportsDnsScheme(saved.scheme)) {
        setState(
          () => _inputError =
              AppLocalizations.of(context)!.dnsCustomUnsupportedByCore,
        );
        return;
      }
    }
    var next = settingsCtrl.dnsSettings.copyWith(presetId: preset.id);
    // Когда пользователь выбирает конкретную плашечку DNS, явно переключаем
    // приоритет на его выбор, чтобы DNS подписки не перекрыл настройку втихую.
    if (hasSubDns &&
        next.preferenceMode == DnsPreferenceMode.subscriptionFirst) {
      next = next.copyWith(preferenceMode: DnsPreferenceMode.alwaysSelected);
    }
    await settingsCtrl.setDnsSettings(next);
  }

  Future<void> _applyNextDns(
    SettingsController settingsCtrl,
    AppLocalizations l10n,
  ) async {
    final id = _nextDnsController.text.trim();
    if (DnsCatalog.nextDnsEndpoint(id) == null) {
      setState(() => _inputError = l10n.dnsNextDnsInvalidId);
      return;
    }
    setState(() {
      _inputError = null;
      _editingPresetId = null;
    });
    await settingsCtrl.setDnsSettings(
      settingsCtrl.dnsSettings.copyWith(
        presetId: DnsSettings.nextDnsPresetId,
        preferenceMode: DnsPreferenceMode.alwaysSelected,
        nextDnsProfileId: id,
      ),
    );
  }

  Future<void> _applyCustomAddress(
    SettingsController settingsCtrl,
    AppLocalizations l10n,
  ) async {
    final addr = _customUrlController.text.trim();
    final endpoint = DnsEndpoint.tryParse(addr);
    if (endpoint == null) {
      setState(() => _inputError = l10n.dnsCustomInvalidAddress);
      return;
    }
    if (!settingsCtrl.effectiveTunnelCore.capabilities
        .supportsDnsScheme(endpoint.scheme)) {
      setState(() => _inputError = l10n.dnsCustomUnsupportedByCore);
      return;
    }
    setState(() {
      _inputError = null;
      _editingPresetId = null;
    });
    await settingsCtrl.setDnsSettings(
      settingsCtrl.dnsSettings.copyWith(
        presetId: DnsSettings.customPresetId,
        preferenceMode: DnsPreferenceMode.alwaysSelected,
        customAddress: addr,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsCtrl = context.watch<SettingsController>();
    final dnsSettings = settingsCtrl.dnsSettings;
    _syncControllers(dnsSettings);
    final subDns = _readSubscriptionDns(settingsCtrl);
    final resolved = DnsResolutionService.resolve(
      settings: dnsSettings,
      subscriptionDns: subDns,
    );
    final isAdvanced = settingsCtrl.mode == UiExperienceMode.advanced;
    final filtered = _selectedCategory == null
        ? DnsCatalog.presets
        : DnsCatalog.forCategory(_selectedCategory!);
    final activeEditorId = _editingPresetId ?? dnsSettings.presetId;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) => FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: CustomScrollView(
          controller: scrollController,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.dnsSheetTitle,
                              style: AppTypography.h3.copyWith(
                                color: context.palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.dnsSheetSubtitle,
                            style: AppTypography.caption.copyWith(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FocusHighlightBox(
                      borderRadius: BorderRadius.circular(24),
                      child: IconButton(
                        focusColor: AppColors.transparent,
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: l10n.commonClose,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DnsActiveBanner(
                      resolved: resolved,
                      settings: dnsSettings,
                      onModeChanged: (mode) => settingsCtrl.setDnsSettings(
                        dnsSettings.copyWith(preferenceMode: mode),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _CategoryTabs(
                      selected: _selectedCategory,
                      onSelect: (c) => setState(() => _selectedCategory = c),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final preset = filtered[index];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DnsProviderCard(
                        preset: preset,
                        selected: dnsSettings.presetId == preset.id ||
                            _editingPresetId == preset.id,
                        isAdvancedMode: isAdvanced,
                        customEndpointOverride:
                            preset.id == DnsSettings.nextDnsPresetId
                                ? DnsCatalog.nextDnsEndpoint(
                                    dnsSettings.nextDnsProfileId,
                                  )?.rawAddress
                                : (preset.id == DnsSettings.customPresetId
                                    ? dnsSettings.customAddress
                                    : null),
                        onTap: () => _selectPreset(
                          settingsCtrl,
                          preset,
                          subDns != null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (preset.requiresProfileId &&
                          activeEditorId == DnsSettings.nextDnsPresetId)
                        DnsCustomInputBox(
                          controller: _nextDnsController,
                          label: l10n.dnsNextDnsIdLabel,
                          hint: l10n.dnsNextDnsIdHint,
                          errorText: _inputError,
                          onApply: () => _applyNextDns(settingsCtrl, l10n),
                        ),
                      if (preset.isCustom &&
                          activeEditorId == DnsSettings.customPresetId)
                        DnsCustomInputBox(
                          controller: _customUrlController,
                          label: l10n.dnsCustomAddressLabel,
                          hint: l10n.dnsCustomAddressHint,
                          errorText: _inputError,
                          onApply: () =>
                              _applyCustomAddress(settingsCtrl, l10n),
                        ),
                    ],
                  );
                },
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                28 + viewInsetsBottom,
              ),
              sliver: SliverToBoxAdapter(
                child: DnsFallbackSelectorCard(
                  settings: dnsSettings,
                  onChanged: (fallbackId) => settingsCtrl.setDnsSettings(
                    fallbackId == null
                        ? dnsSettings.copyWith(
                            clearFallbackPresetId: true,
                          )
                        : dnsSettings.copyWith(
                            fallbackPresetId: fallbackId,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelect});

  final DnsCategory? selected;
  final ValueChanged<DnsCategory?> onSelect;

  static const List<DnsCategory?> _tabs = [
    null,
    DnsCategory.general,
    DnsCategory.adblock,
    DnsCategory.security,
    DnsCategory.family,
    DnsCategory.regional,
    DnsCategory.custom,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final cat in _tabs)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                autofocus: selected == cat,
                label: Text(DnsL10n.categoryLabel(l10n, cat)),
                selected: selected == cat,
                selectedColor: brand.withOpacity(0.18),
                side: BorderSide(
                  color: selected == cat
                      ? brand
                      : theme.colorScheme.outlineVariant.withOpacity(0.4),
                ),
                onSelected: (_) => onSelect(cat),
              ),
            ),
        ],
      ),
    );
  }
}
