/// Какое ядро везёт сессию и почему выбрано именно оно.
library;

import 'package:flutter/foundation.dart';

import 'tunnel_core.dart';

/// Причина выбора ядра для сессии.
///
/// Причины с [isFallback] отвечают на вопрос «почему не shoes»: счётчики по
/// ним показывают, какой пробел shoes закрывать первым, прежде чем убирать
/// sing-box.
enum TunnelCoreChoiceReason {
  /// shoes — ядро по умолчанию на этой платформе, и оно умеет всё, что нужно.
  preferred,

  /// Пользователь выбрал ядро сам.
  userChoice,

  /// На этой платформе ядром по умолчанию выбран sing-box.
  platformDefault,

  /// Нужен shoes, но на этом устройстве или в этой установке его нет.
  shoesUnavailable,

  /// Узел VLESS Reality: shoes не повторяет поведение браузера и дробление TLS.
  realityCamouflage,

  /// Протокол узла, транспорт или их сочетание в каскаде shoes не поддерживает.
  unsupportedProtocol,

  /// Режим маршрутизации, правила, наборы `.srs` или обход портала shoes здесь
  /// не выражает.
  unsupportedRouting,

  /// Адрес DNS со схемой, которую shoes не принимает.
  unsupportedDns,

  /// Другая причина: shoes не смог собрать конфигурацию.
  other;

  /// Означает ли причина, что shoes нужен был, но подключение он взять не смог.
  ///
  /// Только такие причины стоит объяснять пользователю: норма и осознанный
  /// выбор пояснений не требуют.
  bool get isFallback => switch (this) {
        TunnelCoreChoiceReason.shoesUnavailable ||
        TunnelCoreChoiceReason.realityCamouflage ||
        TunnelCoreChoiceReason.unsupportedProtocol ||
        TunnelCoreChoiceReason.unsupportedRouting ||
        TunnelCoreChoiceReason.unsupportedDns ||
        TunnelCoreChoiceReason.other =>
          true,
        TunnelCoreChoiceReason.preferred ||
        TunnelCoreChoiceReason.userChoice ||
        TunnelCoreChoiceReason.platformDefault =>
          false,
      };
}

/// Решение «какое ядро везёт сессию» вместе с его причиной.
@immutable
class TunnelCoreChoice {
  /// Создаёт решение: [core] выбрано по причине [reason].
  const TunnelCoreChoice(this.core, this.reason);

  /// Запасное ядро вместо shoes по причине [reason].
  const TunnelCoreChoice.fallback(this.reason) : core = TunnelCore.singBox;

  /// Ядро, которому досталась сессия.
  final TunnelCore core;

  /// Почему досталась именно оно.
  final TunnelCoreChoiceReason reason;

  /// Ключ для журнала: ядро и причина в одной строке.
  String get key => '${core.name}|${reason.name}';

  /// Разбирает ключ журнала; `null` — запись незнакома (старый или чужой
  /// формат) и должна быть пропущена, а не ронять чтение.
  static TunnelCoreChoice? fromKey(String key) {
    final parts = key.split('|');
    if (parts.length != 2) return null;
    for (final core in TunnelCore.values) {
      if (core.name != parts[0]) continue;
      for (final reason in TunnelCoreChoiceReason.values) {
        if (reason.name == parts[1]) return TunnelCoreChoice(core, reason);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TunnelCoreChoice && other.core == core && other.reason == reason;

  @override
  int get hashCode => Object.hash(core, reason);

  @override
  String toString() => 'TunnelCoreChoice(${core.name}, ${reason.name})';
}
