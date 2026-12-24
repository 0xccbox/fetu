import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import 'dns_custom_controls.dart';
import 'dns_provider_card.dart';

/// Единая карточка-список DNS-пресетов с тонкими разделителями.
///
/// Группировка в один контейнер делает каталог плотным и аккуратным,
/// а поля ввода NextDNS/свой адрес раскрываются прямо под своей строкой.
class DnsListCard extends StatelessWidget {
  /// Создаёт список DNS-пресетов.
  const DnsListCard({
    super.key,
    required this.presets,
    required this.selectedId,
    required this.editingPresetId,
    required this.onSelect,
    required this.nextDnsController,
    required this.customUrlController,
    required this.onApplyNextDns,
    required this.onApplyCustom,
    this.nextDnsRaw,
    this.customRaw,
    this.inputError,
  });

  /// Пресеты для показа в текущей вкладке.
  final List<DnsPreset> presets;

  /// Сохранённый выбранный пресет.
  final String selectedId;

  /// Пресет, чьё поле ввода сейчас раскрыто.
  final String? editingPresetId;

  /// Выбор строки пресета.
  final ValueChanged<DnsPreset> onSelect;

  /// Сохранённый адрес NextDNS (для отображения в строке).
  final String? nextDnsRaw;

  /// Сохранённый свой адрес (для отображения в строке).
  final String? customRaw;

  /// Текст ошибки валидации поля ввода.
  final String? inputError;

  /// Контроллер поля ID профиля NextDNS.
  final TextEditingController nextDnsController;

  /// Контроллер поля своего адреса DNS.
  final TextEditingController customUrlController;

  /// Применить ID профиля NextDNS.
  final VoidCallback onApplyNextDns;

  /// Применить свой адрес DNS.
  final VoidCallback onApplyCustom;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor = scheme.outlineVariant.withValues(alpha: 0.35);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(
          alpha: isDark ? 0.22 : 0.42,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < presets.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: dividerColor),
            DnsProviderCard(
              preset: presets[i],
              selected: selectedId == presets[i].id ||
                  editingPresetId == presets[i].id,
              customEndpointOverride: _endpointOverride(presets[i]),
              onTap: () => onSelect(presets[i]),
            ),
            if (editingPresetId == presets[i].id &&
                presets[i].requiresProfileId)
              DnsCustomInputBox(
                controller: nextDnsController,
                label: l10n.dnsNextDnsIdLabel,
                hint: l10n.dnsNextDnsIdHint,
                errorText: inputError,
                onApply: onApplyNextDns,
              ),
            if (editingPresetId == presets[i].id && presets[i].isCustom)
              DnsCustomInputBox(
                controller: customUrlController,
                label: l10n.dnsCustomAddressLabel,
                hint: l10n.dnsCustomAddressHint,
                errorText: inputError,
                onApply: onApplyCustom,
              ),
          ],
        ],
      ),
    );
  }

  String? _endpointOverride(DnsPreset preset) {
    if (preset.id == DnsSettings.nextDnsPresetId) return nextDnsRaw;
    if (preset.id == DnsSettings.customPresetId) return customRaw;
    return null;
  }
}
