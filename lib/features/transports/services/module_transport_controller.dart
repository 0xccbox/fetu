/// Менеджер внешних модулей: адаптеры, расположение бинарников, DNS и рантайм.
library;

import 'dart:async';
import 'dart:convert';

import '../../../core/transports/transport_descriptor.dart';
import '../../../core/transports/transport_module_controller.dart';
import '../../../core/transports/transport_module_runtime.dart';
import 'module_adapter.dart';
import 'module_config_guard.dart';
import 'module_executable_locator.dart';
import 'olcrtc_module_adapter.dart';
import 'stormdns_module_adapter.dart';

/// Реализация [TransportModuleController] поверх [TransportModuleRuntime].
class ModuleTransportController implements TransportModuleController {
  /// Создаёт контроллер.
  ModuleTransportController({
    required TransportModuleRuntime runtime,
    List<ModuleAdapter>? adapters,
    ModuleExecutableLocator? locateExecutable,
    List<String> defaultDnsServers = const ['1.1.1.1', '8.8.8.8', '9.9.9.9'],
  })  : _runtime = runtime,
        _adapters = {
          for (final adapter in adapters ??
              const <ModuleAdapter>[
                OlcRtcModuleAdapter(),
                StormDnsModuleAdapter(),
              ])
            adapter.moduleId: adapter,
        },
        _locateExecutable =
            locateExecutable ?? ModuleExecutableResolver().locate,
        _defaultDnsServers = List.unmodifiable(defaultDnsServers);

  final TransportModuleRuntime _runtime;
  final Map<String, ModuleAdapter> _adapters;
  final ModuleExecutableLocator _locateExecutable;
  final List<String> _defaultDnsServers;

  final StreamController<TransportModuleStatus> _statusController =
      StreamController<TransportModuleStatus>.broadcast();
  final Map<String, StreamSubscription<TransportModuleStatus>> _watchers = {};
  final Map<String, _ActiveModule> _active = {};
  final Map<String, _PendingStart> _pending = {};
  bool _disposed = false;

  @override
  Stream<TransportModuleStatus> get statuses => _statusController.stream;

  @override
  TransportModuleEndpoint? endpointFor(String moduleId) {
    final status = _runtime.statusOf(moduleId);
    if (status.state != TransportModuleState.ready &&
        status.state != TransportModuleState.degraded) {
      return null;
    }
    return status.endpoint;
  }

  @override
  TransportModuleStatus statusOf(String moduleId) =>
      _runtime.statusOf(moduleId);

  @override
  Future<TransportModuleEndpoint> ensureStarted({
    required TransportDescriptor descriptor,
    required Map<String, dynamic> config,
    required List<String> dnsServers,
  }) async {
    if (_disposed) {
      throw const TransportModuleException(
        TransportModuleErrorCode.stopped,
        'Module controller is disposed',
      );
    }
    final moduleId = descriptor.moduleId ?? descriptor.id;
    final adapter = _adapters[moduleId];
    if (adapter == null) {
      throw TransportModuleException(
        TransportModuleErrorCode.unsupported,
        'No adapter registered for module $moduleId',
      );
    }
    _validateRawConfig(adapter, config);
    final normalized = adapter.normalize(config);
    adapter.validate(normalized);
    ModuleConfigGuard.validate(descriptor, normalized);
    final resolvedDns = _resolveDns(moduleId, normalized, dnsServers);
    final signature = _signature(normalized, resolvedDns);
    final active = _active[moduleId];
    if (active != null && active.signature == signature) {
      final endpoint = endpointFor(moduleId);
      if (endpoint != null) return endpoint;
    }
    final pending = _pending[moduleId];
    if (pending != null) {
      if (pending.signature == signature) return pending.future;
      try {
        await pending.future;
      } catch (_) {
        // Новая конфигурация всё равно должна получить свежий запуск.
      }
      return ensureStarted(
        descriptor: descriptor,
        config: config,
        dnsServers: dnsServers,
      );
    }
    final future = _start(
      descriptor: descriptor,
      moduleId: moduleId,
      adapter: adapter,
      normalized: normalized,
      resolvedDns: resolvedDns,
      signature: signature,
    );
    _pending[moduleId] = _PendingStart(signature, future);
    future.whenComplete(() {
      if (identical(_pending[moduleId]?.future, future)) {
        _pending.remove(moduleId);
      }
    }).ignore();
    return future;
  }

  void _validateRawConfig(ModuleAdapter adapter, Map<String, dynamic> config) {
    for (final key in config.keys) {
      if (!adapter.isAllowedField(key)) {
        throw TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'Module config field "$key" is not allowed',
        );
      }
    }
  }

  Future<TransportModuleEndpoint> _start({
    required TransportDescriptor descriptor,
    required String moduleId,
    required ModuleAdapter adapter,
    required Map<String, dynamic> normalized,
    required List<String> resolvedDns,
    required String signature,
  }) async {
    if (_disposed) {
      throw const TransportModuleException(
        TransportModuleErrorCode.stopped,
        'Module controller is disposed',
      );
    }
    _watch(moduleId);
    final executable = await _locateExecutable(moduleId);
    if (executable == null || executable.trim().isEmpty) {
      throw TransportModuleException(
        TransportModuleErrorCode.executableMissing,
        'Executable for $moduleId not found',
      );
    }
    final endpoint = await _runtime.start(
      descriptor: descriptor,
      config: normalized,
      dnsServers: resolvedDns,
      buildLaunch: (context) => adapter.buildLaunch(context, executable),
    );
    _active[moduleId] = _ActiveModule(signature);
    return endpoint;
  }

  void _watch(String moduleId) {
    if (_watchers.containsKey(moduleId)) return;
    _watchers[moduleId] = _runtime.watch(moduleId).listen((status) {
      if (!_statusController.isClosed) _statusController.add(status);
    });
  }

  List<String> _resolveDns(
    String moduleId,
    Map<String, dynamic> config,
    List<String> fallback,
  ) {
    final explicit = config['resolvers'] ?? config['dns_servers'];
    if (explicit is List && explicit.isNotEmpty) {
      return List.unmodifiable(explicit.map((e) => '$e'));
    }
    final single = config['dns_server'];
    if (single is String && single.trim().isNotEmpty) {
      return List.unmodifiable([single.trim()]);
    }
    if (fallback.isNotEmpty) return List.unmodifiable(fallback);
    return _defaultDnsServers;
  }

  String _signature(Map<String, dynamic> config, List<String> dnsServers) =>
      jsonEncode(
        _canonical({'config': config, 'dns': dnsServers}),
      );

  static Object? _canonical(Object? value) {
    if (value is Map) {
      final entries = [
        for (final entry in value.entries)
          MapEntry('${entry.key}', _canonical(entry.value)),
      ]..sort((a, b) => a.key.compareTo(b.key));
      return {for (final entry in entries) entry.key: entry.value};
    }
    if (value is List) return [for (final item in value) _canonical(item)];
    return value;
  }

  @override
  Future<void> stop(String moduleId) async {
    _active.remove(moduleId);
    await _runtime.stop(moduleId);
  }

  @override
  Future<void> stopAll() async {
    final ids = <String>{
      ..._adapters.keys,
      ..._active.keys,
      ..._pending.keys,
    };
    for (final id in ids) {
      try {
        await stop(id);
      } catch (_) {
        // Останавливаем остальные модули даже если один уже упал.
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final watcher in _watchers.values) {
      await watcher.cancel();
    }
    _watchers.clear();
    _active.clear();
    await _runtime.dispose();
    if (!_statusController.isClosed) await _statusController.close();
  }
}

class _ActiveModule {
  const _ActiveModule(this.signature);

  final String signature;
}

class _PendingStart {
  const _PendingStart(this.signature, this.future);

  final String signature;
  final Future<TransportModuleEndpoint> future;
}
