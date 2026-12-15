import 'dart:convert';

import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/tunnel_notification_payload.dart';
import 'package:fetu/features/settings/models/ui_experience_mode.dart';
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

    test('уведомление скрывает адрес при пустом имени', () {
      final payload = encode(target: node(name: '🇳🇱 '));
      expect(payload['nodeName'], isEmpty);
    });

    test('уведомление скрывает адрес, даже если он используется как имя', () {
      final payload = encode(target: node(name: 'NL1.example.com'));
      expect(payload['nodeName'], isEmpty);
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

    test('передаёт страну, режим «Авто» и единицы объёма', () {
      final payload = encode();

      expect(payload['countryCode'], 'NL');
      expect(payload['autoLabel'], 'Авто');
      expect(payload['byteUnits'], 'Б,КБ,МБ,ГБ');
    });

    test('закреплённый канал убирает метку «Авто»', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
        ),
      ) as Map<String, dynamic>;

      expect(payload['autoLabel'], '');
    });

    test('заглушка страны «??» не уходит в уведомление', () {
      final payload = encode(
        target: node().copyWith(countryCode: '??'),
      );

      expect(payload['countryCode'], '');
    });

    test('простой режим заменяет название протокола человеческим', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          mode: UiExperienceMode.simple,
        ),
      ) as Map<String, dynamic>;

      expect(payload['protocolLabel'], AppLocalizationsRu().uxTermSmartAccess);
    });

    test('передаёт подписи качества канала, задержки и кнопки «Авто»', () {
      final payload = encode();

      expect(payload['pingUnit'], 'мс');
      expect(payload['qualityDegraded'], 'Нестабильно');
      expect(payload['qualityBad'], 'Нет связи');
      expect(payload['autoButtonLabel'], 'Авто');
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
      expect(payload['autoLabel'], 'Auto');
      expect(payload['byteUnits'], 'B,KB,MB,GB');
    });

    test('различает XHTTP и TCP одного Reality в чипах', () {
      const xhttp = ServerNode(
        id: 'node-1',
        name: 'Германия',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.vlessReality,
        config: <String, dynamic>{},
        channelKey: 'vlessReality:xhttp',
      );
      final tcp = xhttp.copyWith(channelKey: 'vlessReality:tcp');

      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: xhttp,
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          availableChannels: [xhttp, tcp],
        ),
      ) as Map<String, dynamic>;

      expect(payload['protocolLabel'], 'VLESS Reality · XHTTP');
      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(
        options.map((e) => e['id']),
        ['auto', 'vlessReality:tcp', 'vlessReality:xhttp'],
      );
      expect(options[1]['active'], isFalse);
      expect(options[2]['active'], isTrue);
      expect(options[1]['label'], 'VLESS Reality · TCP');
      expect(options[2]['label'], 'VLESS Reality · XHTTP');
    });

    test('не отдаёт protocolOptions, если у узла только один протокол', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          availableProtocols: const [ProtocolType.hysteria2],
        ),
      ) as Map<String, dynamic>;

      expect(payload['protocolOptions'], isEmpty);
    });

    test('собирает чипы протоколов с активным «Авто» и протоколами узла', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(protocol: ProtocolType.anytls),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          availableProtocols: const [
            ProtocolType.hysteria2,
            ProtocolType.vlessReality,
            ProtocolType.anytls,
            ProtocolType.naive,
          ],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(options.length, 4);
      expect(options[0], {'id': 'auto', 'label': 'Авто', 'active': false});
      expect(options[1], {'id': 'hysteria2', 'label': 'HY2', 'active': false});
      expect(
        options[2],
        {'id': 'vlessReality', 'label': 'Reality', 'active': false},
      );
      expect(options[3], {'id': 'anytls', 'label': 'AnyTLS', 'active': true});
    });

    test('гарантирует присутствие активного протокола при >3 доступных', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(protocol: ProtocolType.naive),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          availableProtocols: const [
            ProtocolType.hysteria2,
            ProtocolType.vlessReality,
            ProtocolType.anytls,
            ProtocolType.naive,
          ],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(
        options.map((e) => e['id']),
        ['auto', 'hysteria2', 'vlessReality', 'naive'],
      );
      expect(options.last['active'], isTrue);
    });

    test('в простом режиме группирует протоколы по понятным категориям', () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(protocol: ProtocolType.anytls),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          mode: UiExperienceMode.simple,
          availableProtocols: const [
            ProtocolType.hysteria2,
            ProtocolType.vlessReality,
            ProtocolType.anytls,
          ],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(options.length, 3);
      expect(options[0]['label'], 'Авто');
      expect(options[1]['label'], AppLocalizationsRu().uxTermSmartAccess);
      expect(options[2]['label'], AppLocalizationsRu().uxTermMaxStealth);
    });

    test(
        'в простом режиме сохраняет active при совпадении подписи двух каналов',
        () {
      const anytls = ServerNode(
        id: 'node-1',
        name: 'Германия',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.anytls,
        config: <String, dynamic>{},
        channelKey: 'anytls',
      );
      final naive = anytls.copyWith(
        protocol: ProtocolType.naive,
        channelKey: 'naive',
      );
      final hy2 = anytls.copyWith(
        protocol: ProtocolType.hysteria2,
        channelKey: 'hysteria2',
      );

      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: naive,
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          mode: UiExperienceMode.simple,
          availableChannels: [hy2, anytls, naive],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final naiveChip = options.firstWhere((e) => e['id'] == 'naive');
      expect(naiveChip['label'], ProtocolType.naive.shortLabel);
      expect(naiveChip['active'], isTrue);
    });

    test('не теряет чипы для legacy-кандидатов без channelKey', () {
      const legacyHy2 = ServerNode(
        id: 'node-1',
        name: 'Германия',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.hysteria2,
        config: <String, dynamic>{},
      );
      final legacyAnytls = legacyHy2.copyWith(protocol: ProtocolType.anytls);

      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: legacyHy2,
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          availableChannels: [legacyHy2, legacyAnytls],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(options.map((e) => e['id']), ['auto', 'hysteria2', 'anytls']);
      expect(options[1]['active'], isTrue);
    });

    test('сокращает метки при 3+ каналах в расширенном режиме', () {
      const hy2 = ServerNode(
        id: 'node-1',
        name: 'Германия',
        countryCode: 'DE',
        address: 'de.example.com',
        protocol: ProtocolType.hysteria2,
        config: <String, dynamic>{},
        channelKey: 'hysteria2',
      );
      final xhttp = hy2.copyWith(
        protocol: ProtocolType.vlessReality,
        channelKey: 'vlessReality:xhttp',
      );
      final tcp = hy2.copyWith(
        protocol: ProtocolType.vlessReality,
        channelKey: 'vlessReality:tcp',
      );

      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: xhttp,
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          mode: UiExperienceMode.advanced,
          availableChannels: [hy2, xhttp, tcp],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(
        options.map((e) => e['label']),
        ['Авто', 'HY2', 'Reality · TCP', 'Reality · XHTTP'],
      );
    });

    test('порядок чипов не меняется при перестановке кандидатов после switch',
        () {
      final payload = jsonDecode(
        TunnelNotificationPayload.encode(
          node: node(protocol: ProtocolType.anytls),
          l10n: AppLocalizationsRu(),
          languageTag: 'ru',
          isAuto: false,
          availableProtocols: const [
            ProtocolType.anytls,
            ProtocolType.hysteria2,
          ],
        ),
      ) as Map<String, dynamic>;

      final options = (payload['protocolOptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(options.map((e) => e['id']), ['auto', 'hysteria2', 'anytls']);
      expect(payload['timeLabel'], 'Время');
    });
  });
}
