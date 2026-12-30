/// Иммутабельный снимок конфигурации маршрутизации для сетевого ядра.
///
/// Собирает трёхслойный приоритет правил:
/// 1. Пользовательские исключения (высший приоритет, не затираются подпиской).
/// 2. Активные пакеты (провайдера и глобального каталога) + `.srs` rule-sets.
/// 3. Базовый режим (`route.final`: proxy или direct) + локальная сеть + Split-DNS.
library;

import 'package:meta/meta.dart';

import '../../connection/models/local_rule_set_ref.dart';
import '../../connection/models/pinned_exit.dart';
import '../../settings/models/dns_settings.dart';
import 'routing_mode.dart';
import 'split_rule.dart';

/// Полный снимок маршрутизации, передаваемый в `SingBoxConfigGenerator`.
@immutable
class RoutingSnapshot {
  /// Создаёт снимок маршрутизации.
  const RoutingSnapshot({
    this.mode = RoutingMode.global,
    this.bypassLocalNetwork = true,
    this.blockLocalNetwork = false,
    this.splitDnsEnabled = true,
    this.userRules = const <SplitRule>[],
    this.packRules = const <SplitRule>[],
    this.ruleSets = const <LocalRuleSetRef>[],
    this.bypassDomains = const <String>[],
    this.captiveBypassDomains = const <String>[],
    this.primaryDns,
    this.fallbackDns,
    this.bootstrapDns,
    this.blockStun = true,
    this.blockStunPorts = false,
    this.strictIsolation = false,
    this.ipv6Enabled = false,
    this.excludePackages = const <String>[],
    this.pinnedExits = const <PinnedExit>[],
    this.droppedInlineRules = 0,
  });

  /// Выбранный пользователем режим маршрутизации.
  final RoutingMode mode;

  /// Автоматически пускать приватные/локальные подсети (роутер, принтеры, умный дом) напрямую.
  final bool bypassLocalNetwork;

  /// Явно запрещать обращения к локальной сети (Wi-Fi устройствам) в любом режиме.
  final bool blockLocalNetwork;

  /// Разделять DNS: direct-домены и direct-наборы резолвить через локальный DNS,
  /// остальное — через защищённый DoH внутри туннеля.
  final bool splitDnsEnabled;

  /// Слой 1 (высший приоритет): личные правила пользователя.
  final List<SplitRule> userRules;

  /// Слой 2: активные инлайн-правила включённых пакетов (каталог + провайдер).
  final List<SplitRule> packRules;

  /// Слой 2 (бинарный): локальные `.srs`-наборы включённых пакетов и подписки.
  final List<LocalRuleSetRef> ruleSets;

  /// Служебные домены подписки, которые всегда идут напрямую (`direct`)
  /// независимо от режима маршрутизации, чтобы обновление подписки не
  /// ломалось при проблемах с туннелем.
  final List<String> bypassDomains;

  /// Домены обнаружения и входа Captive Portal (добавляются при входе в Wi-Fi
  /// с авторизацией, чтобы страница логина открывалась даже при отключённом splitDns).
  final List<String> captiveBypassDomains;

  /// Основной удалённый DNS-резолвер (`remote-dns`).
  final DnsEndpoint? primaryDns;

  /// Резервный удалённый DNS-резолвер (`remote-dns-fallback`).
  final DnsEndpoint? fallbackDns;

  /// Проверенный в текущей сети шифрованный DoH/DoT для доменов узлов.
  final DnsEndpoint? bootstrapDns;

  /// Разрешать отсечение WebRTC/STUN (`protocol: 'stun' -> reject`), но только
  /// когда маршрут по умолчанию идёт мимо VPN: `selective` или строгая
  /// изоляция. В `global`/`smart` STUN идёт через туннель — иначе ломаются
  /// звонки Telegram (tgcalls v2 использует STUN-проверки WebRTC).
  final bool blockStun;

  /// Дополнительно резать стандартные UDP-порты STUN/TURN (3478, 5349, 19302-19305).
  final bool blockStunPorts;

  /// Активен ли режим строгой изоляции (запрет LAN/IPv6 и обходов).
  final bool strictIsolation;

  /// Разрешено ли туннелирование IPv6 (`prefer_ipv4` вместо `ipv4_only`).
  final bool ipv6Enabled;

  /// Пакеты Android-приложений, полностью исключённые из VPN-туннеля
  /// (`tun.exclude_package`): их трафик идёт мимо VPN.
  final List<String> excludePackages;

  /// Разрешённые закреплённые выходы для правил [RuleAction.server].
  ///
  /// Собираются DI-слоем из текущих подписок; отсутствие узла здесь означает,
  /// что его приложения закрываются (`reject`), а не уходят в обход.
  final List<PinnedExit> pinnedExits;

  /// Сколько JSON-записей правил не поместилось в лимит inline-правил и было
  /// отброшено при сборке снимка (аудит A15). Ненулевое значение показывается
  /// пользователю как предупреждение.
  final int droppedInlineRules;

  /// Возвращает копию снимка с указанными переопределениями.
  RoutingSnapshot copyWith({
    RoutingMode? mode,
    bool? bypassLocalNetwork,
    bool? blockLocalNetwork,
    bool? splitDnsEnabled,
    List<SplitRule>? userRules,
    List<SplitRule>? packRules,
    List<LocalRuleSetRef>? ruleSets,
    List<String>? bypassDomains,
    List<String>? captiveBypassDomains,
    DnsEndpoint? primaryDns,
    DnsEndpoint? fallbackDns,
    DnsEndpoint? bootstrapDns,
    bool? blockStun,
    bool? blockStunPorts,
    bool? strictIsolation,
    bool? ipv6Enabled,
    List<String>? excludePackages,
    List<PinnedExit>? pinnedExits,
    int? droppedInlineRules,
  }) =>
      RoutingSnapshot(
        mode: mode ?? this.mode,
        bypassLocalNetwork: bypassLocalNetwork ?? this.bypassLocalNetwork,
        blockLocalNetwork: blockLocalNetwork ?? this.blockLocalNetwork,
        splitDnsEnabled: splitDnsEnabled ?? this.splitDnsEnabled,
        userRules: userRules ?? this.userRules,
        packRules: packRules ?? this.packRules,
        ruleSets: ruleSets ?? this.ruleSets,
        bypassDomains: bypassDomains ?? this.bypassDomains,
        captiveBypassDomains: captiveBypassDomains ?? this.captiveBypassDomains,
        primaryDns: primaryDns ?? this.primaryDns,
        fallbackDns: fallbackDns ?? this.fallbackDns,
        bootstrapDns: bootstrapDns ?? this.bootstrapDns,
        blockStun: blockStun ?? this.blockStun,
        blockStunPorts: blockStunPorts ?? this.blockStunPorts,
        strictIsolation: strictIsolation ?? this.strictIsolation,
        ipv6Enabled: ipv6Enabled ?? this.ipv6Enabled,
        excludePackages: excludePackages ?? this.excludePackages,
        pinnedExits: pinnedExits ?? this.pinnedExits,
        droppedInlineRules: droppedInlineRules ?? this.droppedInlineRules,
      );

  /// Итоговый упорядоченный список активных инлайн-правил (Слой 1 → Слой 2).
  ///
  /// В режиме [RoutingMode.global] применяются только явные пользовательские
  /// правила и блокировки (реклама/трекеры), чтобы не нарушать приватность
  /// «весь трафик через VPN».
  List<SplitRule> get effectiveInlineRules => List.unmodifiable([
        for (final rule in userRules)
          if (rule.enabled) rule,
        for (final rule in packRules)
          if (rule.enabled) rule,
      ]);
}
