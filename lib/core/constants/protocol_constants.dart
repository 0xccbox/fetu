import '../../features/connection/models/server_node.dart';

/// Таймауты и пороги переключения протоколов в цепочке failover.
abstract final class ProtocolConstants {
  /// Отображаемое имя единого сетевого ядра.
  static const String singBoxDisplayName = 'sing-box';

  /// Закреплённая версия ядра `Leadaxe/sing-box-lx`.
  static const String singBoxVersion = '1.14.10-lx.60';

  /// Протоколы, поддерживаемые единым ядром `sing-box-lx`.
  static const List<ProtocolType> supportedProtocols = [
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
    ProtocolType.trojan,
    ProtocolType.trusttunnel,
    ProtocolType.masque,
    ProtocolType.olcrtc,
    ProtocolType.stormdns,
  ];

  /// Таймаут рукопожатия для Hysteria 2 (UDP).
  static const Duration hysteria2HandshakeTimeout = Duration(seconds: 5);

  /// Таймаут рукопожатия для AmneziaWG (UDP L3 CPS).
  static const Duration amneziaWgHandshakeTimeout = Duration(seconds: 5);

  /// Таймаут рукопожатия для VLESS Reality (TCP / XHTTP).
  static const Duration vlessRealityHandshakeTimeout = Duration(seconds: 10);

  /// Таймаут рукопожатия для AnyTLS (TCP TLS padding).
  static const Duration anytlsHandshakeTimeout = Duration(seconds: 10);

  /// Таймаут рукопожатия для NaiveProxy (TCP HTTP/2).
  static const Duration naiveProxyHandshakeTimeout = Duration(seconds: 10);

  /// Порог потерь пакетов (в процентах) для ухода с UDP на TCP-стелс.
  static const double maxUdpPacketLossPercent = 15.0;

  /// Имитация установки туннеля в UI-моке (без сетевого ядра).
  static const Duration mockConnectDelay = Duration(seconds: 2);

  /// Имитация отключения туннеля в UI-моке.
  static const Duration mockDisconnectDelay = Duration(seconds: 1);

  /// Таймаут ожидания реального результата live-reload от нативного слоя.
  ///
  /// `reloadConfig` закрывается нативом только по факту применения конфига;
  /// таймаут страхует от зависания, если сервис умер до ответа.
  static const Duration liveReloadTimeout = Duration(seconds: 20);

  /// Таймаут ожидания ответа `connect` от нативного слоя.
  ///
  /// В ответ входит ожидание системного диалога VPN-разрешения: если его
  /// результат потерян (активити пересоздано, процесс прибит), вызов завис бы
  /// навсегда, а мьютекс операций — вместе с ним, и VPN больше не запускался
  /// бы до перезапуска приложения. Таймаут возвращает сервис в рабочее
  /// состояние честной ошибкой.
  static const Duration nativeConnectTimeout = Duration(seconds: 60);

  /// Общий предел времени состояния `connecting` (включая верификацию трафика
  /// и внутренний перебор каналов одним выбранным узлом). Дольше — сторож
  /// останавливает зависший старт, чтобы UI не висел бесконечно без отмены.
  static const Duration connectWatchdogTimeout = Duration(seconds: 45);

  /// Предел ожидания стартовой предпроверки сети (DNS/ограничения оператора)
  /// до выставления статуса `connecting`.
  static const Duration connectPreflightTimeout = Duration(seconds: 4);

  /// Максимум узлов, которые перебирает «Умный выбор» за один запуск, если
  /// лучшие кандидаты не проходят проверку реального трафика.
  static const int smartConnectMaxNodeAttempts = 3;

  /// Лимит ожидания одного умного кандидата при старте с выключенным VPN,
  /// прежде чем перейти к следующему лучшему узлу.
  static const Duration smartNodeAttemptConnectTimeout = Duration(seconds: 25);

  /// Период опроса исхода запуска узла в цепочке «Умного выбора».
  static const Duration smartAttemptPollInterval = Duration(milliseconds: 150);

  /// Сколько цепочка «Умного выбора» ждёт завершения собственной отмены
  /// (переход нативного слоя `disconnecting` → `disconnected`).
  static const Duration smartSelfCancelSettleTimeout = Duration(seconds: 3);

  /// Минимальный интервал между записями успеха одного и того же узла+адреса
  /// в историю надёжности сети. Защищает от накрутки бонуса фоновыми reload.
  static const Duration nodeSuccessDedupWindow = Duration(hours: 6);
}
