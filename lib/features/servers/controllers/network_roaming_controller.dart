/// Контроллер управления сетевыми профилями и умным роумингом (ChangeNotifier).
///
/// Управляет:
/// - статусом текущей сети (Wi-Fi, сотовая связь, оператор, MTU);
/// - умным переключением при смене Wi-Fi ↔ LTE (всегда включено);
/// - списком сохранённых профилей и доверенных сетей.
///
/// Умная смена сети, защита от мобильных блокировок и MTU работают
/// автоматически. Пользователь может только выбрать, разрешать ли в сотовой
/// сети UDP-каналы или оставить лишь скрытный TCP.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../connection/models/server_node.dart';
import '../services/network_profile_memory.dart';

/// Контроллер сетевых профилей для UI.
class NetworkRoamingController with ChangeNotifier {
  /// Создаёт контроллер.
  NetworkRoamingController({
    required NetworkProfileMemory memory,
    bool Function()? cellularStealthOnly,
  })  : _memory = memory,
        _cellularStealthOnly = cellularStealthOnly ?? (() => true);

  /// Хранилище профилей сетей.
  final NetworkProfileMemory _memory;

  /// Настройка «в сотовой сети только скрытный TCP-канал».
  final bool Function() _cellularStealthOnly;

  NetworkSnapshot _currentSnapshot = NetworkSnapshot.disconnected();
  List<NetworkProfile> _profiles = const <NetworkProfile>[];
  bool _isLoading = false;
  bool _disposed = false;
  int _snapshotGeneration = 0;

  /// Текущий снимок активной сети.
  NetworkSnapshot get currentSnapshot => _currentSnapshot;

  /// Умная смена сети (Wi-Fi ↔ сотовая) работает всегда.
  bool get isSmartRoamingEnabled => true;

  /// Запрещать ли в сотовой сети UDP-каналы (защита от их блокировки).
  bool get forceCellularStealth => _cellularStealthOnly();

  /// Все сохранённые профили сетей.
  List<NetworkProfile> get profiles => _profiles;

  /// Идёт ли обновление данных.
  bool get isLoading => _isLoading;

  /// Помечена ли сеть с отпечатком [fingerprint] как доверенная.
  bool isTrustedFingerprint(String fingerprint) =>
      _profiles
          .where((p) => p.fingerprint == fingerprint)
          .firstOrNull
          ?.isTrusted ??
      false;

  /// Эффективный MTU для текущей сети: автоматический подбор по типу сети.
  int? get effectiveCurrentMtu => _currentSnapshot.kind == NetworkKind.none
      ? null
      : _currentSnapshot.suggestedMtu;

  /// Помечена ли текущая сеть как доверенная.
  bool get isCurrentNetworkTrusted =>
      isTrustedFingerprint(_currentSnapshot.fingerprint);

  /// Профиль текущей сети (если сохранён).
  NetworkProfile? get currentProfile {
    final currentFp = _currentSnapshot.fingerprint;
    return _profiles.where((p) => p.fingerprint == currentFp).firstOrNull;
  }

  /// Загружает настройки и снимок сети без блокировки старта HTTP-зондом.
  Future<void> initialize() async {
    if (_disposed) return;
    _isLoading = true;
    notifyListeners();

    await _memory.initialize();
    final snapshot = await _memory.currentSnapshot(checkCaptive: false);
    final profiles = await _memory.getAllProfiles();
    if (_disposed) return;
    _currentSnapshot = snapshot;
    _profiles = profiles;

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
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Обновляет текущее состояние сети (вызывается при событиях connectivity).
  /// Фиксирует смену текущей сети и перечитывает профили без гонки асинхронных обновлений.
  Future<void> updateSnapshot(NetworkSnapshot snapshot) async {
    final gen = ++_snapshotGeneration;
    _currentSnapshot = snapshot;
    final updated = await _memory.getAllProfiles();
    if (_disposed || gen != _snapshotGeneration) return;
    _profiles = updated;
    notifyListeners();
  }

  /// Помечает сеть как доверенную (например, домашний Wi-Fi).
  Future<void> setTrusted(String fingerprint, bool isTrusted) async {
    await _memory.setTrusted(fingerprint, isTrusted);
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

  /// Сбрасывает профили сетей к состоянию первого запуска.
  Future<void> resetToDefaults() async {
    _snapshotGeneration++;
    _profiles = const <NetworkProfile>[];
    await _memory.clear();
    notifyListeners();
  }
}
