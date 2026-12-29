/// Память сетевых профилей (Wi-Fi, сотовая связь, операторы).
///
/// Сохраняет статистику успешности и блокировок протоколов с затуханием,
/// предотвращая повторный перебор заведомо заблокированных в данной сети протоколов.
library;

import 'dart:convert';

import '../../../core/constants/server_constants.dart';
import '../../../core/diagnostics/core_event_log.dart';
import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/server_node.dart';
import '../models/network_kind.dart';
import '../models/network_profile.dart';
import '../models/network_snapshot.dart';
import 'network_probe_service.dart';

export '../models/network_kind.dart';
export '../models/network_profile.dart'
    show NetworkProfile, NetworkProfilePreference;
export '../models/network_snapshot.dart';
export '../models/protocol_network_stats.dart';

/// Инъектируемый провайдер отпечатка текущей сети (для тестов).
typedef NetworkFingerprintProvider = Future<String> Function();

/// Сервис памяти сетевых профилей и статистики протоколов.
class NetworkProfileMemory {
  /// Создаёт сервис памяти сети.
  NetworkProfileMemory({
    KeyValueStorage? storage,
    NetworkFingerprintProvider? fingerprintProvider,
    NetworkProbeService? probeService,
  })  : _storage = storage,
        _probeService = probeService ?? NetworkProbeService(),
        _fingerprintProvider = fingerprintProvider;

  final KeyValueStorage? _storage;
  final NetworkProbeService _probeService;
  final NetworkFingerprintProvider? _fingerprintProvider;

  final Map<String, NetworkProfile> _profiles = <String, NetworkProfile>{};
  bool _loaded = false;
  Future<void>? _initFuture;

  /// Загружает сохранённые профили из хранилища (защищено от гонок).
  Future<void> initialize() {
    if (_loaded) return Future<void>.value();
    return _initFuture ??= _doInitialize();
  }

  Future<void> _doInitialize() async {
    final storage = _storage;
    if (storage == null) {
      _loaded = true;
      return;
    }
    try {
      final raw = await storage.read(
        key: ServerConstants.networkMemoryStorageKey,
      );
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            if (entry.value is Map<String, dynamic>) {
              _profiles[entry.key] = NetworkProfile.fromJson(
                entry.value as Map<String, dynamic>,
              );
            }
          }
        }
      }
    } catch (_) {
      // Повреждённый кэш не блокирует работу.
    } finally {
      _loaded = true;
    }
  }

  /// Возвращает обезличенный отпечаток текущей сети.
  Future<String> currentFingerprint() async {
    if (_fingerprintProvider != null) {
      try {
        return await _fingerprintProvider();
      } catch (_) {
        return 'default';
      }
    }
    final snapshot = await _probeService.probeCurrentNetwork();
    return snapshot.fingerprint;
  }

  /// Возвращает текущий снимок сети.
  Future<NetworkSnapshot> currentSnapshot({bool checkCaptive = false}) async {
    return _probeService.probeCurrentNetwork(checkCaptive: checkCaptive);
  }

  /// Возвращает профиль сети по отпечатку (или текущей сети).
  Future<NetworkProfile?> getProfile({String? fingerprint}) async {
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    return _profiles[fp];
  }

  /// Возвращает предпочтительный протокол для текущей сети (обратная совместимость).
  Future<NetworkProfilePreference?> getPreferred({String? fingerprint}) async {
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final profile = _profiles[fp];
    return profile?.toPreference();
  }

  /// Выбирает лучший протокол для текущей сети из списка доступных [candidates].
  Future<ProtocolType> selectBestProtocol(
    List<ProtocolType> candidates, {
    Iterable<ServerNode>? channelNodes,
    String? fingerprint,
    DateTime? now,
    NetworkSnapshot? snapshot,
  }) async {
    if (candidates.isEmpty) return ProtocolType.vlessReality;
    if (candidates.length == 1) return candidates.first;

    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final profile = _profiles[fp];
    if (profile == null) {
      // Если профиль ещё не сохранён, но известно, что сеть сотовая —
      // ставим в приоритет TCP (Reality), если UDP не подтверждён.
      // Готовый снимок сети от наблюдателя избавляет от повторного зонда.
      final effectiveSnapshot = snapshot ?? await currentSnapshot();
      if (effectiveSnapshot.kind.isCellular) {
        final tcpProtocols = <ProtocolType>{
          for (final node in channelNodes ?? const <ServerNode>[])
            if (node.supportsTcp && node.protocol.coreSupported) node.protocol,
        };
        final firstTcp = candidates.where(tcpProtocols.contains).firstOrNull;
        if (firstTcp != null) return firstTcp;
      }
      return candidates.first;
    }
    return profile.selectBestProtocol(candidates, now: now);
  }

  /// Фиксирует успешную работу [protocol] в сети.
  Future<void> recordSuccess({
    required ProtocolType protocol,
    String? relayId,
    int? latencyMs,
    String? fingerprint,
    DateTime? at,
  }) async {
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final timestamp = at ?? DateTime.now();

    final existing = _profiles[fp];
    final kind = _inferKind(fp);
    final displayName = existing?.displayName ?? _inferDisplayName(fp, kind);

    final profile = (existing ??
            NetworkProfile(
              fingerprint: fp,
              kind: kind,
              displayName: displayName,
              updatedAt: timestamp,
            ))
        .recordSuccess(
      protocol: protocol,
      relayId: relayId,
      latencyMs: latencyMs,
      at: timestamp,
    );

    _profiles[fp] = profile;
    await _persist();
  }

  /// Фиксирует сбой подключения или глушение протокола в сети.
  Future<void> recordFailure({
    required ProtocolType protocol,
    String? fingerprint,
    DateTime? at,
  }) async {
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final timestamp = at ?? DateTime.now();

    final existing = _profiles[fp];
    final kind = _inferKind(fp);
    final displayName = existing?.displayName ?? _inferDisplayName(fp, kind);

    final profile = (existing ??
            NetworkProfile(
              fingerprint: fp,
              kind: kind,
              displayName: displayName,
              updatedAt: timestamp,
            ))
        .recordFailure(
      protocol: protocol,
      at: timestamp,
    );

    _profiles[fp] = profile;
    await _persist();
  }

  /// Фиксирует подтверждённое подключение через конкретный узел в сети.
  ///
  /// В отличие от [recordSuccess] (статистика протокола), привязывает
  /// результат к `id` узла, чтобы «Умный выбор» различал серверы, а не только
  /// семейства протоколов.
  Future<void> recordNodeSuccess({
    required String nodeId,
    String nodeAddress = '',
    String? fingerprint,
    DateTime? at,
  }) async {
    if (nodeId.isEmpty) return;
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final timestamp = at ?? DateTime.now();
    final updated =
        (_profiles[fp] ?? _newProfile(fp, timestamp)).recordNodeSuccess(
      nodeId: nodeId,
      nodeAddress: nodeAddress,
      at: timestamp,
    );
    _profiles[fp] = updated;
    await _persist();
  }

  /// Фиксирует сбой конкретного узла в сети; штраф со временем затухает.
  Future<void> recordNodeFailure({
    required String nodeId,
    String nodeAddress = '',
    String? fingerprint,
    DateTime? at,
  }) async {
    if (nodeId.isEmpty) return;
    await initialize();
    final fp = fingerprint ?? await currentFingerprint();
    final timestamp = at ?? DateTime.now();
    final updated =
        (_profiles[fp] ?? _newProfile(fp, timestamp)).recordNodeFailure(
      nodeId: nodeId,
      nodeAddress: nodeAddress,
      at: timestamp,
    );
    _profiles[fp] = updated;
    await _persist();
  }

  NetworkProfile _newProfile(String fingerprint, DateTime timestamp) {
    final kind = _inferKind(fingerprint);
    return NetworkProfile(
      fingerprint: fingerprint,
      kind: kind,
      displayName: _inferDisplayName(fingerprint, kind),
      updatedAt: timestamp,
    );
  }

  /// Помечает сеть как доверенную (например, домашний Wi-Fi).
  Future<void> setTrusted(String fingerprint, bool isTrusted) async {
    await initialize();
    final existing = _profiles[fingerprint];
    final kind = _inferKind(fingerprint);
    final displayName =
        existing?.displayName ?? _inferDisplayName(fingerprint, kind);
    final profile = (existing ??
            NetworkProfile(
              fingerprint: fingerprint,
              kind: kind,
              displayName: displayName,
              updatedAt: DateTime.now(),
            ))
        .copyWith(isTrusted: isTrusted);
    _profiles[fingerprint] = profile;
    await _persist();
  }

  /// Задаёт кастомный размер MTU для сети (или сбрасывает при `null`).
  Future<void> setCustomMtu(String fingerprint, int? mtu) async {
    final normalized = NetworkProfile.normalizeMtu(mtu);
    if (mtu != null && normalized == null) return;
    await initialize();
    final existing = _profiles[fingerprint];
    final kind = _inferKind(fingerprint);
    final displayName =
        existing?.displayName ?? _inferDisplayName(fingerprint, kind);
    final profile = (existing ??
            NetworkProfile(
              fingerprint: fingerprint,
              kind: kind,
              displayName: displayName,
              updatedAt: DateTime.now(),
            ))
        .copyWith(customMtu: normalized, clearCustomMtu: normalized == null);
    _profiles[fingerprint] = profile;
    await _persist();
  }

  /// Возвращает все сохранённые профили.
  Future<List<NetworkProfile>> getAllProfiles() async {
    await initialize();
    return List.unmodifiable(_profiles.values);
  }

  /// Убирает ссылки на удалённые узлы и их историю надёжности.
  ///
  /// Статистика протоколов и остальных узлов сохраняется.
  Future<void> forgetRelayIds(Set<String> relayIds) async {
    if (relayIds.isEmpty) return;
    await initialize();
    var changed = false;
    for (final id in _profiles.keys.toList()) {
      final profile = _profiles[id]!;
      var updated = profile;
      final relay = profile.preferredRelayId;
      if (relay != null && relayIds.contains(relay)) {
        updated = updated.copyWith(clearPreferredRelayId: true);
      }
      if (profile.nodeReliability.isNotEmpty) {
        final kept = {
          for (final entry in profile.nodeReliability.entries)
            if (!relayIds.contains(entry.value.nodeId)) entry.key: entry.value,
        };
        if (kept.length != profile.nodeReliability.length) {
          updated = updated.copyWith(
            nodeReliability: Map.unmodifiable(kept),
          );
        }
      }
      if (!identical(updated, profile)) {
        _profiles[id] = updated;
        changed = true;
      }
    }
    if (changed) await _persist();
  }

  /// Очищает сохранённую память сетей.
  Future<void> clear() async {
    _profiles.clear();
    final storage = _storage;
    if (storage != null) {
      await storage.delete(key: ServerConstants.networkMemoryStorageKey);
    }
  }

  Future<void> _persist() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final encoded = jsonEncode({
        for (final entry in _profiles.entries) entry.key: entry.value.toJson(),
      });
      await storage.write(
        key: ServerConstants.networkMemoryStorageKey,
        value: encoded,
      );
    } catch (_) {
      CoreEventLog.instance.recordSubsystemIssue(
        'network_memory_save_failed',
        level: CoreLogLevel.warn,
      );
    }
  }

  static NetworkKind _inferKind(String fingerprint) {
    if (fingerprint.startsWith('wifi:')) return NetworkKind.wifi;
    if (fingerprint.startsWith('cell:')) return NetworkKind.cellular;
    if (fingerprint.startsWith('eth:')) return NetworkKind.ethernet;
    return NetworkKind.other;
  }

  static String _inferDisplayName(String fingerprint, NetworkKind kind) {
    return switch (kind) {
      NetworkKind.wifi => 'Сеть Wi-Fi',
      NetworkKind.cellular => 'Мобильный интернет',
      NetworkKind.ethernet => 'Проводная сеть',
      _ => 'Подключение к сети',
    };
  }
}
