/// Ядро туннеля — движок, который шифрует и перевозит трафик (sing-box или shoes).
///
/// Ядро выбирается в одной точке (`TunnelCoreSelector`) и определяет, какой
/// генератор конфигурации собрать и какие протоколы узлов вообще доступны.
library;

import 'package:flutter/foundation.dart';

import 'server_node.dart';

/// Что умеет ядро туннеля. Генератор и failover опираются на эти факты, а не
/// на догадки о «должно работать».
@immutable
class TunnelCoreCapabilities {
  /// Создаёт описание возможностей ядра.
  const TunnelCoreCapabilities({
    required this.protocols,
    required this.dnsSchemes,
    required this.supportsHotReload,
    required this.supportsTrafficStats,
    required this.supportsPerAppRules,
    required this.supportsBrowserFingerprint,
    required this.supportsTlsFragmentation,
  });

  /// Протоколы узлов, для которых ядро умеет собрать конфиг.
  ///
  /// Детали (например, AmneziaWG с CPS-полями или XHTTP-транспорт) проверяет
  /// сам генератор — он бросает `ConfigGenerationException`.
  final Set<ProtocolType> protocols;

  /// Схемы URI пользовательских DNS-серверов, которые ядро принимает.
  ///
  /// Голый IP трактуется как `udp`. Неподдерживаемая схема — явная ошибка
  /// генерации, а не молчаливая подмена резолвера.
  final Set<String> dnsSchemes;

  /// Принимает ли ядро DNS-адрес со схемой [scheme] (регистр не важен).
  bool supportsDnsScheme(String scheme) =>
      dnsSchemes.contains(scheme.toLowerCase());

  /// Умеет ли ядро заменить конфиг без разрыва туннеля (Zero-Drop).
  final bool supportsHotReload;

  /// Умеет ли ядро (или ОС вокруг него) отдавать счётчики байт для UI.
  ///
  /// sing-box — через FFI; shoes — через статистику UID приложения
  /// (`ShoesTrafficStats`), с честными нулями там, где ОС её не отдаёт.
  final bool supportsTrafficStats;

  /// Правила «по приложениям»: у sing-box — внутри ядра, у shoes — через
  /// `VpnService.Builder` (прямые/прокси-приложения разделяет ОС).
  /// Блокировку одного приложения shoes не поддерживает.
  final bool supportsPerAppRules;

  /// Отпечаток браузера для TLS-клиента (uTLS; критично для Reality).
  final bool supportsBrowserFingerprint;

  /// Фрагментация TLS ClientHello (критично для Reality на «грязных» каналах).
  final bool supportsTlsFragmentation;
}

/// Доступные ядра туннеля.
enum TunnelCore {
  /// sing-box — ядро по умолчанию на всех платформах.
  singBox(
    capabilities: TunnelCoreCapabilities(
      protocols: _singBoxProtocols,
      dnsSchemes: {'https', 'tls', 'quic', 'h3', 'udp', 'tcp'},
      supportsHotReload: true,
      supportsTrafficStats: true,
      supportsPerAppRules: true,
      supportsBrowserFingerprint: true,
      supportsTlsFragmentation: true,
    ),
  ),

  /// shoes — второе ядро только для Android, включается флагом разработчика.
  ///
  /// Возможности сверены с исходниками v0.3.8 (см. план и `docs/reference/`):
  /// нет reload в FFI, нет uTLS-отпечатка и TLS-фрагментации, нет AmneziaWG
  /// и Mieru. Правила по приложениям применяет ОС (`VpnService.Builder`),
  /// счётчики — через статистику UID приложения.
  shoes(
    capabilities: TunnelCoreCapabilities(
      protocols: _shoesProtocols,
      // Сверено с исходниками v0.3.8 (`src/dns/parsed.rs`): DoQ (`quic`) нет.
      dnsSchemes: {'https', 'tls', 'h3'},
      supportsHotReload: false,
      supportsTrafficStats: true,
      supportsPerAppRules: true,
      supportsBrowserFingerprint: false,
      supportsTlsFragmentation: false,
    ),
  );

  const TunnelCore({required this.capabilities});

  /// Возможности ядра.
  final TunnelCoreCapabilities capabilities;

  /// Имя `--dart-define`, которым разработчик включает второе ядро.
  ///
  /// Одно и то же значение включает и Gradle (`fetu.shoesCore`), и Dart:
  /// пока оно не задано, `libshoes.so` нет в APK и переключатель скрыт.
  static const String buildFlagKey = 'FETU_TUNNEL_CORE';

  /// Значение флага сборки (`''`, если не задан).
  static const String buildFlag = String.fromEnvironment(buildFlagKey);

  /// Допускает ли сборка проверку второго ядра на Android.
  static bool get isSwitchable =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      buildFlag.trim().toLowerCase() == 'shoes';

  /// Ядро по имени (регистр и `-`/`_` не важны) или `null`, если имя незнакомо.
  ///
  /// Имена совпадают с тем, что уходит в нативный слой (`core: 'singBox'`).
  static TunnelCore? fromName(String? name) {
    final normalized =
        name?.trim().toLowerCase().replaceAll(RegExp('[-_]'), '');
    for (final core in TunnelCore.values) {
      if (core.name.toLowerCase() == normalized) return core;
    }
    return null;
  }
}

const Set<ProtocolType> _singBoxProtocols = {
  ProtocolType.hysteria2,
  ProtocolType.amneziaWg,
  ProtocolType.vlessReality,
  ProtocolType.anytls,
  ProtocolType.naive,
  ProtocolType.shadowsocks,
  ProtocolType.wireguard,
  ProtocolType.vless,
  ProtocolType.tuic,
  ProtocolType.vmess,
  ProtocolType.shadowTls,
};

const Set<ProtocolType> _shoesProtocols = {
  ProtocolType.hysteria2,
  ProtocolType.vlessReality,
  ProtocolType.anytls,
  ProtocolType.naive,
  ProtocolType.shadowsocks,
  ProtocolType.vless,
  ProtocolType.tuic,
  ProtocolType.vmess,
  ProtocolType.shadowTls,
};
