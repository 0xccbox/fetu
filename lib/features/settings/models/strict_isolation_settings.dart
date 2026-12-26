/// Иммутабельные настройки режима «Строгая изоляция» (Lockdown).
library;

import 'dart:convert';

import 'package:meta/meta.dart';

/// Конфигурация режима максимальной сетевой изоляции.
///
/// Режим не перезаписывает пользовательские списки Split Tunneling и
/// пользовательский тумблер Kill Switch, а временно перекрывает их политикой
/// на время активности (AGENTS.md, правило 10).
@immutable
class StrictIsolationSettings {
  /// Создаёт настройки строгой изоляции.
  const StrictIsolationSettings({
    this.enabled = false,
    this.blockLan = true,
    this.pinExitIp = true,
    this.blockLanAlways = false,
    this.pinExitIpAlways = false,
  });

  /// Включён ли режим строгой изоляции.
  final bool enabled;

  /// Закрывать ли доступ к локальной сети в режиме «Максимум».
  final bool blockLan;

  /// Удерживать ли Kill Switch при смене выходного IP/страны в «Максимуме».
  final bool pinExitIp;

  /// Закрывать ли доступ к локальной сети в обычных режимах («Местные напрямую», «Мой список»).
  final bool blockLanAlways;

  /// Следить ли за выходным IP/страной в обычных режимах.
  final bool pinExitIpAlways;

  /// Действует ли сейчас блокировка устройств в локальной сети.
  bool get effectiveBlockLan => enabled ? blockLan : blockLanAlways;

  /// Действует ли сейчас слежение за выходным IP/страной.
  bool get effectivePinExitIp => enabled ? pinExitIp : pinExitIpAlways;

  /// Возвращает копию с обновлённой блокировкой LAN для текущего режима.
  StrictIsolationSettings withEffectiveBlockLan(bool value) =>
      enabled ? copyWith(blockLan: value) : copyWith(blockLanAlways: value);

  /// Возвращает копию с обновлённым слежением за адресом для текущего режима.
  StrictIsolationSettings withEffectivePinExitIp(bool value) =>
      enabled ? copyWith(pinExitIp: value) : copyWith(pinExitIpAlways: value);

  /// Возвращает обновлённую копию настроек.
  StrictIsolationSettings copyWith({
    bool? enabled,
    bool? blockLan,
    bool? pinExitIp,
    bool? blockLanAlways,
    bool? pinExitIpAlways,
  }) =>
      StrictIsolationSettings(
        enabled: enabled ?? this.enabled,
        blockLan: blockLan ?? this.blockLan,
        pinExitIp: pinExitIp ?? this.pinExitIp,
        blockLanAlways: blockLanAlways ?? this.blockLanAlways,
        pinExitIpAlways: pinExitIpAlways ?? this.pinExitIpAlways,
      );

  /// Сериализует настройки в JSON-строку для `KeyValueStorage`.
  String toJsonString() => jsonEncode({
        'enabled': enabled,
        'blockLan': blockLan,
        'pinExitIp': pinExitIp,
        'blockLanAlways': blockLanAlways,
        'pinExitIpAlways': pinExitIpAlways,
      });

  /// Восстанавливает настройки из JSON-строки; при ошибке возвращает дефолт.
  factory StrictIsolationSettings.fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const StrictIsolationSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const StrictIsolationSettings();
      }
      return StrictIsolationSettings(
        enabled: decoded['enabled'] == true,
        blockLan: decoded['blockLan'] != false,
        pinExitIp: decoded['pinExitIp'] != false,
        blockLanAlways: decoded['blockLanAlways'] == true,
        pinExitIpAlways: decoded['pinExitIpAlways'] == true,
      );
    } catch (_) {
      return const StrictIsolationSettings();
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StrictIsolationSettings &&
          other.enabled == enabled &&
          other.blockLan == blockLan &&
          other.pinExitIp == pinExitIp &&
          other.blockLanAlways == blockLanAlways &&
          other.pinExitIpAlways == pinExitIpAlways;

  @override
  int get hashCode => Object.hash(
        enabled,
        blockLan,
        pinExitIp,
        blockLanAlways,
        pinExitIpAlways,
      );
}
