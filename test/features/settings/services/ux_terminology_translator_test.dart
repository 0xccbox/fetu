import 'package:fetu/features/connection/models/connection_error.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/failover/models/failover_event.dart';
import 'package:fetu/features/failover/models/protocol_health.dart';
import 'package:fetu/features/settings/services/ux_terminology_translator.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Прямые экземпляры сгенерированных классов (без виджет-байндинга).
  final ru = AppLocalizationsRu();
  final en = AppLocalizationsEn();

  group('UxTerminologyTranslator.protocolLabel', () {
    test('UDP → «Умный доступ»', () {
      for (final protocol in [
        ProtocolType.hysteria2,
        ProtocolType.amneziaWg,
        ProtocolType.wireguard,
        ProtocolType.tuic,
      ]) {
        expect(
          UxTerminologyTranslator.protocolLabel(ru, protocol),
          ru.uxTermSmartAccess,
        );
        expect(
          UxTerminologyTranslator.protocolLabel(en, protocol),
          en.uxTermSmartAccess,
        );
      }
    });

    test('TCP-стелс → «Максимальная скрытность»', () {
      for (final protocol in [
        ProtocolType.vlessReality,
        ProtocolType.anytls,
        ProtocolType.naive,
        ProtocolType.mieru,
        ProtocolType.vless,
        ProtocolType.shadowTls,
      ]) {
        expect(
          UxTerminologyTranslator.protocolLabel(ru, protocol),
          ru.uxTermMaxStealth,
        );
      }
    });

    test('Shadowsocks и VMess → «Классическая защита»', () {
      expect(
        UxTerminologyTranslator.protocolLabel(ru, ProtocolType.shadowsocks),
        ru.uxTermClassicProtection,
      );
      expect(
        UxTerminologyTranslator.protocolLabel(ru, ProtocolType.vmess),
        ru.uxTermClassicProtection,
      );
    });

    test('в human-подписи нет технических имён', () {
      for (final protocol in ProtocolType.values) {
        final label = UxTerminologyTranslator.protocolLabel(ru, protocol);
        expect(label, isNot(contains('Reality')));
        expect(label, isNot(contains('Hysteria')));
        expect(label, isNot(contains('Shadowsocks')));
      }
    });

    test('protocolLabelWithTech добавляет техническое имя рядом', () {
      expect(
        UxTerminologyTranslator.protocolLabelWithTech(
          ru,
          ProtocolType.hysteria2,
        ),
        '${ru.uxTermSmartAccess} · Hysteria 2',
      );
      expect(
        UxTerminologyTranslator.protocolLabelWithTech(
          ru,
          ProtocolType.vlessReality,
        ),
        '${ru.uxTermMaxStealth} · VLESS Reality',
      );
    });
  });

  group('UxTerminologyTranslator.connectionStateLabel', () {
    test('все состояния локализованы (RU/EN)', () {
      for (final state in ConnectionState.values) {
        expect(
          UxTerminologyTranslator.connectionStateLabel(ru, state),
          isNotEmpty,
        );
        expect(
          UxTerminologyTranslator.connectionStateLabel(en, state),
          isNotEmpty,
        );
      }
      expect(
        UxTerminologyTranslator.connectionStateLabel(
          ru,
          ConnectionState.connected,
        ),
        'Подключено',
      );
      expect(
        UxTerminologyTranslator.connectionStateLabel(
          en,
          ConnectionState.disconnected,
        ),
        'Disconnected',
      );
    });
  });

  group('UxTerminologyTranslator.failoverReasonLabel', () {
    FailoverEvent event(FailoverReason reason) => FailoverEvent(
          timestamp: DateTime(2026),
          fromProtocol: ProtocolType.hysteria2,
          toProtocol: ProtocolType.vlessReality,
          reason: reason,
          health: ProtocolHealth.degraded,
        );

    test('причины failover — человеческие, без технических имён', () {
      final labels = {
        FailoverReason.timeout: UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.timeout),
        ),
        FailoverReason.packetLoss: UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.packetLoss),
        ),
        FailoverReason.blocked: UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.blocked),
        ),
        FailoverReason.handshakeFailed:
            UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.handshakeFailed),
        ),
        FailoverReason.manual: UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.manual),
        ),
        FailoverReason.networkChange:
            UxTerminologyTranslator.failoverReasonLabel(
          ru,
          event(FailoverReason.networkChange),
        ),
      };
      for (final label in labels.values) {
        expect(label, isNotEmpty);
        expect(label.contains('Hysteria'), isFalse);
        expect(label.contains('Reality'), isFalse);
      }
      expect(
        labels[FailoverReason.timeout],
        ru.failoverReasonTimeout,
      );
    });

    test('сообщение о переключении — с человеческим именем протокола', () {
      final message = UxTerminologyTranslator.failoverSwitchMessage(
        ru,
        event(FailoverReason.blocked),
      );
      expect(message, ru.failoverSwitchedTo(ru.uxTermMaxStealth));
    });
  });

  group('UxTerminologyTranslator.errorLabel', () {
    test('все коды ошибок подключения локализованы', () {
      for (final code in ConnectionError.values) {
        expect(
          UxTerminologyTranslator.connectionErrorLabel(ru, code),
          isNotEmpty,
        );
        expect(
          UxTerminologyTranslator.connectionErrorLabel(en, code),
          isNotEmpty,
        );
      }
    });

    test('заголовок защиты от утечек — человеческий в RU и EN', () {
      expect(
        UxTerminologyTranslator.killSwitchTitle(ru),
        ru.settingsKillSwitchTitle,
      );
      expect(
        UxTerminologyTranslator.killSwitchTitle(en),
        en.settingsKillSwitchTitle,
      );
      expect(UxTerminologyTranslator.killSwitchTitle(ru), 'Защита от утечек');
    });

    test('все коды ошибок Split Tunneling локализованы', () {
      for (final code in SplitTunnelError.values) {
        expect(
          UxTerminologyTranslator.splitTunnelErrorLabel(ru, code),
          isNotEmpty,
        );
        expect(
          UxTerminologyTranslator.splitTunnelErrorLabel(en, code),
          isNotEmpty,
        );
      }
    });
  });
}
