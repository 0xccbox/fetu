/// Данные узла для системного уведомления о работе VPN.
///
/// Уведомление рисуется нативно (Android RemoteViews), поэтому Flutter
/// передаёт ему готовый иммутабельный снимок: имя выбранного узла и
/// подпись протокола. Строки статуса локализуются на стороне Dart.
library;

import 'package:meta/meta.dart';

/// Иммутабельный снимок сессии для уведомления.
@immutable
class TunnelSessionInfo {
  /// Создаёт снимок сессии.
  const TunnelSessionInfo({
    required this.nodeName,
    required this.protocolLabel,
  });

  /// Имя выбранного пользователем узла (без эмодзи-флага).
  final String nodeName;

  /// Человекочитаемое имя протокола, например `Hysteria 2`.
  final String protocolLabel;

  @override
  bool operator ==(Object other) =>
      other is TunnelSessionInfo &&
      other.nodeName == nodeName &&
      other.protocolLabel == protocolLabel;

  @override
  int get hashCode => Object.hash(nodeName, protocolLabel);
}
