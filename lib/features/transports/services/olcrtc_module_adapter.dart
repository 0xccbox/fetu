/// Адаптер внешнего модуля OlcRTC (YAML + локальный SOCKS5).
library;

import '../../../core/transports/olcrtc_config.dart';
import '../../../core/transports/olcrtc_yaml_builder.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_adapter.dart';

/// Готовит YAML-конфиг и аргументы запуска `olcrtc`.
class OlcRtcModuleAdapter implements ModuleAdapter {
  const OlcRtcModuleAdapter();

  @override
  String get moduleId => 'olcrtc';

  @override
  bool isAllowedField(String key) => OlcRtcConfig.isAllowedField(key);

  @override
  Map<String, dynamic> normalize(Map<String, dynamic> config) =>
      OlcRtcConfig.normalize(config);

  @override
  void validate(Map<String, dynamic> config) => OlcRtcConfig.validate(config);

  @override
  TransportModuleLaunchSpec buildLaunch(
    TransportModuleContext context,
    String executable,
  ) {
    final yaml = OlcRtcYamlBuilder.buildYaml(
      config: context.config,
      host: context.endpoint.host,
      port: context.endpoint.port,
      dnsServers: context.dnsServers,
    );
    return TransportModuleLaunchSpec(
      executable: executable,
      arguments: const ['config.yaml'],
      files: {'config.yaml': yaml},
    );
  }
}
