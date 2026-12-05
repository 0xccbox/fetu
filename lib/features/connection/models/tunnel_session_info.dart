/// Данные узла для системного уведомления о работе VPN.
///
/// Уведомление рисуется нативно (Android RemoteViews), поэтому Flutter
/// передаёт ему готовый иммутабельный снимок: имя выбранного узла, страна,
/// подпись протокола и режим выбора канала. Строки статуса локализуются на
/// стороне Dart.
library;

import 'package:meta/meta.dart';

/// Иммутабельный снимок сессии для уведомления.
@immutable
class TunnelSessionInfo {
  /// Создаёт снимок сессии.
  const TunnelSessionInfo({
    required this.nodeName,
    required this.protocolLabel,
    this.countryCode = '',
    this.isAuto = true,
  });

  /// Имя выбранного пользователем узла (без эмодзи-флага).
  final String nodeName;

  /// Человекочитаемое имя протокола, например `Hysteria 2`.
  final String protocolLabel;

  /// ISO-код страны узла (`DE`); пусто, если провайдер его не указал.
  final String countryCode;

  /// `true` — канал выбирается автоматически («Авто»), `false` — закреплён.
  final bool isAuto;

  @override
  bool operator ==(Object other) =>
      other is TunnelSessionInfo &&
      other.nodeName == nodeName &&
      other.protocolLabel == protocolLabel &&
      other.countryCode == countryCode &&
      other.isAuto == isAuto;

  @override
  int get hashCode => Object.hash(nodeName, protocolLabel, countryCode, isAuto);
}
