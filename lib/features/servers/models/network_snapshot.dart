/// Иммутабельный снимок текущего физического состояния сети.
library;

import 'package:meta/meta.dart';

import 'network_kind.dart';

/// Снимок текущего сетевого подключения устройства.
@immutable
class NetworkSnapshot {
  /// Создаёт снимок состояния сети.
  const NetworkSnapshot({
    required this.kind,
    required this.fingerprint,
    this.ssid,
    this.carrier,
    this.region,
    this.isMetered = false,
    this.isCaptivePortal = false,
    this.suggestedMtu = 1500,
    required this.timestamp,
  });

  /// Категория подключения (Wi-Fi, сотовая, Ethernet, нет связи).
  final NetworkKind kind;

  /// Обезличенный отпечаток сети без геолокации (`wifi:<hash>`, `cell:<mcc_mnc>`, `eth:wired`, `none`).
  final String fingerprint;

  /// Имя Wi-Fi-сети (SSID) без кавычек. Только для отображения: подпись
  /// строит UI через `AppLocalizations` по [kind] и [ssid].
  final String? ssid;

  /// Название сотового оператора (если доступно).
  final String? carrier;

  /// Страна/регион устройства по локали ОС (`RU`, `IR`, `CN`), если известна.
  final String? region;

  /// Лимитное ли подключение (сотовая сеть или тарифицируемый Wi-Fi).
  final bool isMetered;

  /// Обнаружен ли портал авторизации (страница входа в публичной сети).
  final bool isCaptivePortal;

  /// Рекомендуемый размер MTU для данного физического интерфейса.
  final int suggestedMtu;

  /// Момент замера состояния сети.
  final DateTime timestamp;

  /// Рекомендуемый интервал фоновых замеров задержки для экономии батареи.
  Duration get suggestedLatencyInterval => kind.isCellular
      ? const Duration(seconds: 60)
      : const Duration(seconds: 15);

  /// Снимок при отсутствии сети.
  static NetworkSnapshot disconnected({DateTime? now}) => NetworkSnapshot(
        kind: NetworkKind.none,
        fingerprint: 'none',
        timestamp: now ?? DateTime.now(),
      );

  /// Создаёт копию снимка.
  NetworkSnapshot copyWith({
    NetworkKind? kind,
    String? fingerprint,
    String? ssid,
    String? carrier,
    String? region,
    bool? isMetered,
    bool? isCaptivePortal,
    int? suggestedMtu,
    DateTime? timestamp,
  }) =>
      NetworkSnapshot(
        kind: kind ?? this.kind,
        fingerprint: fingerprint ?? this.fingerprint,
        ssid: ssid ?? this.ssid,
        carrier: carrier ?? this.carrier,
        region: region ?? this.region,
        isMetered: isMetered ?? this.isMetered,
        isCaptivePortal: isCaptivePortal ?? this.isCaptivePortal,
        suggestedMtu: suggestedMtu ?? this.suggestedMtu,
        timestamp: timestamp ?? this.timestamp,
      );

  @override
  bool operator ==(Object other) =>
      other is NetworkSnapshot &&
      other.kind == kind &&
      other.fingerprint == fingerprint &&
      other.ssid == ssid &&
      other.carrier == carrier &&
      other.region == region &&
      other.isMetered == isMetered &&
      other.isCaptivePortal == isCaptivePortal &&
      other.suggestedMtu == suggestedMtu;

  @override
  int get hashCode => Object.hash(
        kind,
        fingerprint,
        ssid,
        carrier,
        region,
        isMetered,
        isCaptivePortal,
        suggestedMtu,
      );
}
