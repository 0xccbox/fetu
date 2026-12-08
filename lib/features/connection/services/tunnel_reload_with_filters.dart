/// Reload конфигурации с фильтрами приложений ядра shoes.
///
/// Правила «по приложениям» не входят в YAML shoes — их применяет ОС через
/// `VpnService.Builder`, поэтому каждый reload несёт фильтры рядом с конфигом.
library;

import '../../../core/platform/vpn_method_channel.dart';
import '../models/tun_app_filters.dart';

extension TunnelReloadWithFilters on VpnMethodChannel {
  /// [reloadConfig] + фильтры приложений одним вызовом.
  Future<void> reloadWithFilters(
    String configJson, {
    required String coreName,
    bool? killSwitchEnabled,
    required TunAppFilters appFilters,
  }) =>
      reloadConfig(
        configJson,
        coreName: coreName,
        killSwitchEnabled: killSwitchEnabled,
        includePackages: appFilters.includePackages,
        excludePackages: appFilters.excludePackages,
      );
}
