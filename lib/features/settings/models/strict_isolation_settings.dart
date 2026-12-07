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
  });

  /// Включён ли режим строгой изоляции.
  final bool enabled;

  /// Закрывать ли доступ к локальной сети (mDNS/SSDP/LAN DNS и приватные подсети).
  final bool blockLan;

  /// Удерживать ли Kill Switch при неожиданной смене выходного IP или страны.
  final bool pinExitIp;

  /// Возвращает обновлённую копию настроек.
  StrictIsolationSettings copyWith({
    bool? enabled,
    bool? blockLan,
    bool? pinExitIp,
  }) =>
      StrictIsolationSettings(
        enabled: enabled ?? this.enabled,
        blockLan: blockLan ?? this.blockLan,
        pinExitIp: pinExitIp ?? this.pinExitIp,
      );

  /// Сериализует настройки в JSON-строку для `KeyValueStorage`.
  String toJsonString() => jsonEncode({
        'enabled': enabled,
        'blockLan': blockLan,
        'pinExitIp': pinExitIp,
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
          other.pinExitIp == pinExitIp;

  @override
  int get hashCode => Object.hash(enabled, blockLan, pinExitIp);
}
