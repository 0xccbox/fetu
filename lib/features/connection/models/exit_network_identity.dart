/// Модели выходного адреса и готовности окружения в режиме «Строгая изоляция».
library;

import 'package:meta/meta.dart';

/// Тип IP выходного узла (по данным подписки провайдера, если указан).
enum NodeIpKind {
  /// Провайдер не передал тип IP.
  unknown,

  /// Резидентный / домашний IP.
  residential,

  /// Провайдерский / ISP-диапазон.
  isp,

  /// Дата-центр / VPS-хостинг.
  datacenter,
}

/// Определённая через туннель внешняя сетевая идентичность (IP + страна).
///
/// Хранится только в памяти; сырой [ip] не должен попадать в логи (правило 16).
@immutable
class ExitNetworkIdentity {
  /// Создаёт снимок выходного адреса.
  const ExitNetworkIdentity({
    required this.ip,
    required this.countryCode,
    required this.checkedAt,
  });

  /// Внешний IP-адрес выхода туннеля.
  final String ip;

  /// Двухбуквенный ISO-код страны выхода (`DE`, `NL`, `US`).
  final String countryCode;

  /// Время последней проверки.
  final DateTime checkedAt;

  /// Маскированный вид IP для безопасного отображения, если нужен краткий формат.
  String get maskedIp {
    if (ip.contains(':')) {
      final parts = ip.split(':');
      return parts.length >= 2 ? '${parts.first}:…:${parts.last}' : 'IPv6';
    }
    final parts = ip.split('.');
    if (parts.length == 4) {
      return '${parts[0]}.${parts[1]}.•.${parts[3]}';
    }
    return ip;
  }

  /// Совпадает ли внешний IP и код страны с другим снимком.
  bool matches(ExitNetworkIdentity other) =>
      ip == other.ip &&
      countryCode.toUpperCase() == other.countryCode.toUpperCase();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExitNetworkIdentity &&
          other.ip == ip &&
          other.countryCode == countryCode;

  @override
  int get hashCode => Object.hash(ip, countryCode);
}

/// Факт неожиданной смены выходного IP или страны, удерживающий Kill Switch.
@immutable
class ExitIpMismatch {
  /// Создаёт описание расхождения выходного адреса.
  const ExitIpMismatch({
    required this.previous,
    required this.current,
    required this.detectedAt,
  });

  /// Ранее закреплённый выходной адрес.
  final ExitNetworkIdentity previous;

  /// Новый обнаруженный выходной адрес.
  final ExitNetworkIdentity current;

  /// Момент фиксации расхождения.
  final DateTime detectedAt;

  /// Изменился ли код страны (иначе изменился только IP внутри той же страны).
  bool get countryChanged =>
      previous.countryCode.toUpperCase() != current.countryCode.toUpperCase();
}

/// Сводка проверки готовности окружения («светофор») для строгой изоляции.
@immutable
class EnvironmentReadiness {
  /// Создаёт снимок готовности окружения.
  const EnvironmentReadiness({
    this.exitIdentity,
    this.isPinned = false,
    this.expectedCountryCode,
    this.deviceTimezoneOffsetMinutes = 0,
    this.deviceLanguageCode = 'en',
    this.timezoneMatches,
    this.languageMatches,
    this.nodeIpKind = NodeIpKind.unknown,
    this.strictRulesActive = false,
    this.killSwitchForced = false,
    this.killSwitchSupported = true,
    this.lanBlocked = false,
  });

  /// Фактический выходной адрес через туннель (если уже проверен).
  final ExitNetworkIdentity? exitIdentity;

  /// Закреплён ли выходной адрес для контроля смены IP.
  final bool isPinned;

  /// Код страны, с которым сравнивается часовой пояс и язык устройства.
  final String? expectedCountryCode;

  /// Смещение часового пояса устройства относительно UTC в минутах.
  final int deviceTimezoneOffsetMinutes;

  /// Язык интерфейса/устройства (`ru`, `en`, ...).
  final String deviceLanguageCode;

  /// Совпадает ли часовой пояс устройства со страной сервера (`null` — неизвестно).
  final bool? timezoneMatches;

  /// Совпадает ли язык устройства со страной сервера (`null` — неизвестно).
  final bool? languageMatches;

  /// Тип IP сервера по данным подписки (если передан провайдером).
  final NodeIpKind nodeIpKind;

  /// Активна ли строгая сетевая конфигурация (Global, remote-dns, блок STUN/UDP).
  final bool strictRulesActive;

  /// Принудительно ли активирован Kill Switch.
  final bool killSwitchForced;

  /// Поддерживает ли текущая платформа системное удержание Kill Switch.
  final bool killSwitchSupported;

  /// Заблокирована ли локальная сеть.
  final bool lanBlocked;

  /// Есть ли предупреждения о заметности окружения (время, язык или дата-центр).
  bool get hasEnvironmentWarnings =>
      timezoneMatches == false ||
      languageMatches == false ||
      nodeIpKind == NodeIpKind.datacenter;

  /// Есть ли хотя бы одна оценённая проверка окружения (чтобы не светить
  /// зелёный «готово» до подключения, пока неизвестны страна и выходной IP).
  bool get hasEvaluatedChecks =>
      exitIdentity != null ||
      timezoneMatches != null ||
      languageMatches != null ||
      nodeIpKind != NodeIpKind.unknown;

  /// Все ли доступные проверки окружения и изоляции в зелёном состоянии.
  bool get isFullyReady =>
      strictRulesActive && hasEvaluatedChecks && !hasEnvironmentWarnings;

  /// Форматирует смещение часового пояса устройства в виде `UTC+3` / `UTC-5:30`.
  String get formattedUtcOffset {
    final total = deviceTimezoneOffsetMinutes;
    final sign = total >= 0 ? '+' : '-';
    final abs = total.abs();
    final hours = abs ~/ 60;
    final mins = abs % 60;
    if (mins == 0) return 'UTC$sign$hours';
    return 'UTC$sign$hours:${mins.toString().padLeft(2, '0')}';
  }
}
