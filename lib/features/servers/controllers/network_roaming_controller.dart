/// Контроллер управления сетевыми профилями и умным роумингом (ChangeNotifier).
///
/// Управляет:
/// - статусом текущей сети (Wi-Fi, сотовая связь, оператор, MTU);
/// - умным переключением при смене Wi-Fi ↔ LTE;
/// - списком сохранённых профилей, их статистикой и кастомными настройками (MTU, доверенные сети).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../core/storage/key_value_storage.dart';
import '../../connection/models/server_node.dart';
import '../services/network_profile_memory.dart';

/// Контроллер сетевых профилей для UI.
class NetworkRoamingController with ChangeNotifier {
  /// Создаёт контроллер.
  NetworkRoamingController({
    required NetworkProfileMemory memory,
    KeyValueStorage? storage,
  })  : _memory = memory,
        _storage = storage;

  final NetworkProfileMemory _memory;
  final KeyValueStorage? _storage;

  static const String _configKey = 'fetu.network_roaming.config.v1';

  NetworkSnapshot _currentSnapshot = NetworkSnapshot.disconnected();
  List<NetworkProfile> _profiles = const <NetworkProfile>[];
  bool _isSmartRoamingEnabled = true;
  bool _forceCellularStealth = true;
  bool _isLoading = false;
  bool _disposed = false;

  /// Текущий снимок активной сети.
  NetworkSnapshot get currentSnapshot => _currentSnapshot;

  /// Включена ли умная адаптация сети (Wi-Fi ↔ Сотовая связь).
  bool get isSmartRoamingEnabled => _isSmartRoamingEnabled;

  /// Принудительно ли уходить на TCP-стелс на сотовых сетях для защиты от блокировок UDP.
  bool get forceCellularStealth => _forceCellularStealth;

  /// Все сохранённые профили сетей.
  List<NetworkProfile> get profiles => _profiles;

  /// Идёт ли обновление данных.
  bool get isLoading => _isLoading;

  /// Помечена ли текущая сеть как доверенная.
  bool get isCurrentNetworkTrusted {
    final currentFp = _currentSnapshot.fingerprint;
    final match =
        _profiles.where((p) => p.fingerprint == currentFp).firstOrNull;
    return match?.isTrusted ?? false;
  }

  /// Профиль текущей сети (если сохранён).
  NetworkProfile? get currentProfile {
    final currentFp = _currentSnapshot.fingerprint;
    return _profiles.where((p) => p.fingerprint == currentFp).firstOrNull;
  }

  /// Загружает настройки и снимок сети без блокировки старта HTTP-зондом.
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _loadConfig();
    await _memory.initialize();
    _currentSnapshot = await _memory.currentSnapshot(checkCaptive: false);
    _profiles = await _memory.getAllProfiles();

    _isLoading = false;
    notifyListeners();
    unawaited(_refreshCaptiveInBackground());
  }

  Future<void> _refreshCaptiveInBackground() async {
    try {
      final verified = await _memory.currentSnapshot(checkCaptive: true);
      if (_disposed) return;
      if (verified.fingerprint == _currentSnapshot.fingerprint &&
          verified.isCaptivePortal != _currentSnapshot.isCaptivePortal) {
        _currentSnapshot = verified;
        notifyListeners();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Обновляет текущее состояние сети (вызывается при событиях connectivity).
  Future<void> updateSnapshot(NetworkSnapshot snapshot) async {
    _currentSnapshot = snapshot;
    _profiles = await _memory.getAllProfiles();
    notifyListeners();
  }

  /// Переключает тумблер умной смены сети.
  Future<void> setSmartRoamingEnabled(bool enabled) async {
    if (_isSmartRoamingEnabled == enabled) return;
    _isSmartRoamingEnabled = enabled;
    notifyListeners();
    await _persistConfig();
  }

  /// Переключает защиту от мобильных блокировок (переход на TCP на Cellular).
  Future<void> setForceCellularStealth(bool enabled) async {
    if (_forceCellularStealth == enabled) return;
    _forceCellularStealth = enabled;
    notifyListeners();
    await _persistConfig();
  }

  /// Помечает сеть как доверенную (например, домашний Wi-Fi).
  Future<void> setTrusted(String fingerprint, bool isTrusted) async {
    await _memory.setTrusted(fingerprint, isTrusted);
    _profiles = await _memory.getAllProfiles();
    notifyListeners();
  }

  /// Задаёт кастомный размер MTU для конкретной сети.
  Future<void> setCustomMtu(String fingerprint, int? mtu) async {
    await _memory.setCustomMtu(fingerprint, mtu);
    _profiles = await _memory.getAllProfiles();
    notifyListeners();
  }

  /// Принудительно закрепляет протокол за сетью.
  Future<void> pinProtocol(String fingerprint, ProtocolType? protocol) async {
    final profile = await _memory.getProfile(fingerprint: fingerprint);
    if (profile == null) return;
    if (protocol != null) {
      await _memory.recordSuccess(
        protocol: protocol,
        fingerprint: fingerprint,
      );
    }
    _profiles = await _memory.getAllProfiles();
    notifyListeners();
  }

  /// Очищает историю сетей.
  Future<void> clearHistory() async {
    await _memory.clear();
    _profiles = const <NetworkProfile>[];
    notifyListeners();
  }

  Future<void> _loadConfig() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final raw = await storage.read(key: _configKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      _isSmartRoamingEnabled = decoded['smart_roaming'] as bool? ?? true;
      _forceCellularStealth = decoded['cellular_stealth'] as bool? ?? true;
    } catch (_) {}
  }

  Future<void> _persistConfig() async {
    final storage = _storage;
    if (storage == null) return;
    try {
      final payload = jsonEncode({
        'smart_roaming': _isSmartRoamingEnabled,
        'cellular_stealth': _forceCellularStealth,
      });
      await storage.write(key: _configKey, value: payload);
    } catch (_) {}
  }
}
