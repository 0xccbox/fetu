/// Переводчик сетевой терминологии на язык пользователя.
///
/// Интерфейс у приложения один: протоколы, причины failover и ошибки
/// показываются человеческими словами, а техническое имя протокола остаётся
/// вторичной подписью (`protocolLabelWithTech`) или в диагностике.
///
/// Чистые статические функции: только маппинг enum → строка
/// из [AppLocalizations], без состояния и побочных эффектов.
library;

import 'package:fetu/l10n/app_localizations.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../connection/models/connection_error.dart';
import '../../connection/models/connection_state.dart';
import '../../connection/models/node_channel.dart';
import '../../connection/models/server_node.dart';
import '../../failover/models/failover_event.dart';
import '../../split_tunnel/models/split_tunnel_error.dart';

/// Переводчик сетевой терминологии на человеческий язык.
abstract final class UxTerminologyTranslator {
  /// Отображаемое имя протокола.
  ///
  /// «Умный доступ» (UDP-рельсы HY2/AWG), «Максимальная скрытность»
  /// (TCP-стелс Reality/Naive/Mieru), «Классическая защита» (Shadowsocks).
  static String protocolLabel(
    AppLocalizations l10n,
    ProtocolType protocol,
  ) =>
      switch (protocol) {
        ProtocolType.hysteria2 ||
        ProtocolType.amneziaWg ||
        ProtocolType.wireguard ||
        ProtocolType.tuic =>
          l10n.uxTermSmartAccess,
        ProtocolType.vlessReality ||
        ProtocolType.anytls ||
        ProtocolType.naive ||
        ProtocolType.mieru ||
        ProtocolType.vless ||
        ProtocolType.shadowTls ||
        ProtocolType.trojan ||
        ProtocolType.trusttunnel ||
        ProtocolType.masque ||
        ProtocolType.olcrtc ||
        ProtocolType.stormdns =>
          l10n.uxTermMaxStealth,
        ProtocolType.shadowsocks ||
        ProtocolType.vmess =>
          l10n.uxTermClassicProtection,
      };

  /// Человеческое имя протокола с техническим рядом: «Умный доступ · Hysteria 2».
  ///
  /// Нужно там, где важна и понятность, и точность (диагностика, отчёты).
  static String protocolLabelWithTech(
    AppLocalizations l10n,
    ProtocolType protocol,
  ) =>
      '${protocolLabel(l10n, protocol)} · ${protocol.displayName}';

  /// Отображаемое имя канала (протокол + транспорт): `Hysteria 2`, `Reality XHTTP`.
  static String channelLabel(NodeChannel channel) => channel.label;

  /// Заголовок настройки блокировки сети при сбое VPN.
  static String killSwitchTitle(AppLocalizations l10n) =>
      l10n.settingsKillSwitchTitle;

  /// Метка состояния подключения.
  static String connectionStateLabel(
    AppLocalizations l10n,
    ConnectionState state,
  ) =>
      switch (state) {
        ConnectionState.disconnected => l10n.statusDisconnected,
        ConnectionState.connecting => l10n.statusConnecting,
        ConnectionState.connected => l10n.statusConnected,
        ConnectionState.disconnecting => l10n.statusDisconnecting,
        ConnectionState.error => l10n.statusError,
      };

  /// Причина failover: человеческое описание без технических имён.
  static String failoverReasonLabel(
    AppLocalizations l10n,
    FailoverEvent event,
  ) =>
      switch (event.reason) {
        FailoverReason.timeout => l10n.failoverReasonTimeout,
        FailoverReason.packetLoss => l10n.failoverReasonPacketLoss,
        FailoverReason.blocked => l10n.failoverReasonBlocked,
        FailoverReason.handshakeFailed => l10n.failoverReasonHandshake,
        FailoverReason.manual => l10n.failoverReasonManual,
        FailoverReason.networkChange => l10n.failoverReasonNetworkChange,
      };

  /// Короткое сообщение «Переключение на X…» для снэкбара и уведомления.
  static String failoverSwitchMessage(
    AppLocalizations l10n,
    FailoverEvent event,
  ) =>
      l10n.failoverSwitchedTo(
        protocolLabel(l10n, event.toProtocol),
      );

  /// Сообщение об ошибке подключения по коду.
  static String connectionErrorLabel(
    AppLocalizations l10n,
    ConnectionError error,
  ) =>
      switch (error) {
        ConnectionError.nodeMissing => l10n.connectionErrorNodeMissing,
        ConnectionError.connectFailed => l10n.connectionErrorConnectFailed,
        ConnectionError.switchFailed => l10n.connectionErrorSwitchFailed,
        ConnectionError.coreUnavailable => l10n.connectionErrorCoreUnavailable,
        ConnectionError.coreIntegrityFailed =>
          l10n.connectionErrorCoreIntegrityFailed,
        ConnectionError.dnsUnsupported => l10n.connectionErrorDnsUnsupported,
        ConnectionError.rulesUnsupported =>
          l10n.connectionErrorRulesUnsupported,
        ConnectionError.elevationRequired =>
          l10n.connectionErrorElevationRequired,
        ConnectionError.disconnectFailed =>
          l10n.connectionErrorDisconnectFailed,
        ConnectionError.killSwitchActive =>
          l10n.connectionErrorKillSwitchActive,
        ConnectionError.killSwitchUnavailable =>
          l10n.connectionErrorKillSwitchUnavailable,
        ConnectionError.channelsExhausted =>
          l10n.connectionErrorChannelsExhausted,
        ConnectionError.operatorRestricted =>
          l10n.connectionErrorOperatorRestricted,
      };

  /// Сообщение об ошибке правил Split Tunneling по коду.
  ///
  /// Числовые параметры (лимиты, длины) берутся из констант,
  /// поэтому код ошибки не требует параметров.
  static String splitTunnelErrorLabel(
    AppLocalizations l10n,
    SplitTunnelError error,
  ) =>
      switch (error) {
        SplitTunnelError.loadFailed => l10n.splitErrorLoadFailed,
        SplitTunnelError.saveFailed => l10n.splitErrorSaveFailed,
        SplitTunnelError.ruleNotFound => l10n.splitErrorRuleNotFound,
        SplitTunnelError.presetUnknown => l10n.splitErrorPresetUnknown,
        SplitTunnelError.noProviderRules => l10n.splitErrorNoProviderRules,
        SplitTunnelError.limitReached => l10n.splitErrorLimitReached(
            SplitTunnelConstants.maxInlineRules,
          ),
        SplitTunnelError.patternTooShort => l10n.splitErrorPatternTooShort(
            SplitTunnelConstants.minPatternLength,
          ),
        SplitTunnelError.patternTooLong => l10n.splitErrorPatternTooLong(
            SplitTunnelConstants.maxPatternLength,
          ),
        SplitTunnelError.patternEmpty => l10n.splitErrorPatternEmpty,
        SplitTunnelError.duplicate => l10n.splitErrorDuplicate,
        SplitTunnelError.invalidRegex => l10n.splitErrorInvalidRegex,
        SplitTunnelError.invalidDomain => l10n.splitErrorInvalidDomain,
        SplitTunnelError.invalidKeyword => l10n.splitErrorInvalidKeyword,
        SplitTunnelError.invalidGeoip => l10n.splitErrorInvalidGeoip,
        SplitTunnelError.invalidPackage => l10n.splitErrorInvalidPackage,
        SplitTunnelError.invalidProcess => l10n.splitErrorInvalidProcess,
        SplitTunnelError.invalidPathPattern =>
          l10n.splitErrorInvalidPathPattern,
        SplitTunnelError.invalidCidr => l10n.splitErrorInvalidCidr,
        SplitTunnelError.reloadFailed => l10n.splitErrorReloadFailed,
        SplitTunnelError.rulesUnsupportedByCore =>
          l10n.splitErrorRulesUnsupportedByCore,
      };
}
