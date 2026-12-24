/// Результат проверки маршрута домена («Куда пойдёт сайт?»).
library;

import 'package:meta/meta.dart';

import 'rule_action.dart';
import 'split_rule.dart';

/// Источник, определивший маршрут для домена.
enum RouteMatchSource {
  /// Совпало личное правило пользователя.
  userRule,

  /// Совпало правило активного пакета (страна, провайдер, глобальный пак).
  packRule,

  /// Служебный обход напрямую: домен подписки/captive или локальная сеть.
  bypass,

  /// Системное правило ядра, которое срабатывает раньше пользовательских
  /// (например, безусловное отклонение multicast-трафика).
  system,

  /// Ни одно правило не совпало — сработал базовый режим (`global`/`smart`/`selective`).
  defaultMode,
}

/// Иммутабельный результат диагностики маршрута конкретного сайта.
@immutable
class RouteCheckResult {
  /// Создаёт результат проверки.
  const RouteCheckResult({
    required this.domain,
    required this.action,
    required this.source,
    this.matchedRule,
    this.matchedPackId,
    this.matchedPackTitle,
    this.recognizedServiceId,
    this.recognizedServiceName,
    this.serviceDomains = const <String>[],
  });

  /// Нормализованный домен или IP-адрес (например, `youtube.com` из
  /// `https://m.youtube.com/watch?v=...` или `192.168.1.1`).
  final String domain;

  /// Итоговое действие: через VPN, напрямую или блокировка.
  final RuleAction action;

  /// Что именно приняло решение.
  final RouteMatchSource source;

  /// Сработавшее правило (если есть).
  final SplitRule? matchedRule;

  /// Идентификатор сработавшего пакета (если решение принял пакет).
  final String? matchedPackId;

  /// Название сработавшего пакета от провайдера (если задано).
  final String? matchedPackTitle;

  /// Идентификатор распознанного популярного сервиса (если домен принадлежит группе CDN).
  final String? recognizedServiceId;

  /// Отображаемое имя распознанного сервиса (например, `YouTube`).
  final String? recognizedServiceName;

  /// Все домены распознанного сервиса (включая CDN).
  final List<String> serviceDomains;

  /// Распознан ли популярный сервис с несколькими CDN-доменами.
  bool get hasServiceGroup =>
      recognizedServiceId != null && serviceDomains.length > 1;
}
