import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_notification_payload.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ServerNode node({
    String name = 'Амстердам-1',
    String address = 'nl1.example.com',
    ProtocolType protocol = ProtocolType.hysteria2,
  }) =>
      ServerNode(
        id: 'node-1',
        name: name,
        countryCode: 'NL',
        address: address,
        protocol: protocol,
        config: const <String, dynamic>{},
      );

  Map<String, dynamic> encode({
    ServerNode? target,
    AppLocalizations? l10n,
    String languageTag = 'ru',
  }) =>
      jsonDecode(
        TunnelNotificationPayload.encode(
          node: target ?? node(),
          l10n: l10n ?? AppLocalizationsRu(),
          languageTag: languageTag,
        ),
      ) as Map<String, dynamic>;

  group('TunnelNotificationPayload', () {
    test('передаёт имя узла и подпись протокола', () {
      final payload = encode();

      expect(payload['nodeName'], 'Амстердам-1');
      expect(payload['protocolLabel'], 'Hysteria 2');
      expect(payload['languageTag'], 'ru');
    });

    test('срезает ведущий эмодзи-флаг из имени узла', () {
      final payload = encode(target: node(name: '🇳🇱 Амстердам-1'));

      expect(payload['nodeName'], 'Амстердам-1');
    });

    test('подставляет адрес, если провайдер не дал имени', () {
      final payload =
          encode(target: node(name: '🇳🇱 ', address: 'nl9.example.com'));

      expect(payload['nodeName'], 'nl9.example.com');
    });

    test('показывает протокол узла, а не запрошенный вручную', () {
      final payload = encode(
        target: node(protocol: ProtocolType.vlessReality),
      );

      expect(payload['protocolLabel'], 'VLESS Reality');
    });

    test('локализует подписи на русский', () {
      final payload = encode(l10n: AppLocalizationsRu());

      expect(payload['statusConnected'], 'VPN активен');
      expect(payload['statusConnecting'], 'Подключение…');
      expect(payload['stopLabel'], 'Стоп');
      expect(payload['speedUnit'], 'Мбит/с');
    });

    test('локализует подписи на английский', () {
      final payload = encode(
        l10n: AppLocalizationsEn(),
        languageTag: 'en',
      );

      expect(payload['statusConnected'], 'VPN is on');
      expect(payload['statusConnecting'], 'Connecting…');
      expect(payload['stopLabel'], 'Stop');
      expect(payload['speedUnit'], 'Mbps');
      expect(payload['languageTag'], 'en');
    });
  });
}
