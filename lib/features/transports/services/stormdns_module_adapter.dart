/// Адаптер внешнего модуля StormDNS (TOML + список резолверов).
library;

import '../../../core/transports/stormdns_config.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_adapter.dart';

/// Готовит TOML-конфиг, resolver-файл и аргументы запуска StormDNS.
class StormDnsModuleAdapter implements ModuleAdapter {
  const StormDnsModuleAdapter();

  @override
  String get moduleId => 'stormdns';

  @override
  bool isAllowedField(String key) => StormDnsConfig.isAllowedField(key);

  @override
  Map<String, dynamic> normalize(Map<String, dynamic> config) =>
      StormDnsConfig.normalize(config);

  @override
  void validate(Map<String, dynamic> config) => StormDnsConfig.validate(
        config,
        fallbackDnsServers: const ['1.1.1.1'],
      );

  @override
  TransportModuleLaunchSpec buildLaunch(
    TransportModuleContext context,
    String executable,
  ) {
    final configToml = StormDnsConfig.buildToml(
      config: context.config,
      listenHost: context.endpoint.host,
      listenPort: context.endpoint.port,
      dnsServers: context.dnsServers,
    );
    final resolvers = StormDnsConfig.buildResolversFile(
      config: context.config,
      dnsServers: context.dnsServers,
    );
    return TransportModuleLaunchSpec(
      executable: executable,
      arguments: const [
        '--config',
        'client_config.toml',
        '--resolvers',
        'client_resolvers.txt',
      ],
      files: {
        'client_config.toml': configToml,
        'client_resolvers.txt': resolvers,
      },
    );
  }
}
