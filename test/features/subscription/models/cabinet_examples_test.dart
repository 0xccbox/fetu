import 'dart:convert';
import 'dart:io';

import 'package:fetu/core/constants/cabinet_constants.dart';
import 'package:fetu/core/security/safe_link_policy.dart';
import 'package:fetu/features/subscription/models/cabinet_content.dart';
import 'package:fetu/features/subscription/models/cabinet_metric.dart';
import 'package:fetu/features/subscription/models/subscription.dart';
import 'package:fetu/features/subscription/services/cabinet_dashboard_resolver.dart';
import 'package:fetu/features/subscription/services/panel_headers_mapper.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// Проверяет, что примеры из `docs/examples` валидны и ничего не теряют при
/// разборе: документация не должна расходиться с кодом.
void main() {
  Future<({Map<String, dynamic> raw, Subscription sub})> load(
    String name,
  ) async {
    final text = File('test/fixtures/cabinet/$name').readAsStringSync();
    final raw = jsonDecode(text) as Map<String, dynamic>;
    // Полный путь парсера подписок (валидация узлов и версии).
    final sub = await SubscriptionParser.parse(text);
    return (raw: raw, sub: sub);
  }

  List<Map<String, dynamic>> rawList(
    Map<String, dynamic> cabinet,
    String key,
  ) =>
      [
        for (final e in (cabinet[key] as List? ?? const []))
          e as Map<String, dynamic>,
      ];

  void expectNothingLost(Map<String, dynamic> raw, Subscription sub) {
    final cabinetRaw = raw['cabinet'] as Map<String, dynamic>;
    final dashboard = sub.cabinet?.dashboard;
    expect(dashboard, isNotNull, reason: 'cabinet.dashboard не разобран');

    expect(dashboard!.schema, cabinetRaw['schema']);
    expect(dashboard.title, isNotNull);
    expect(dashboard.status, isNotNull);
    expect(dashboard.expireAt, isNotNull);
    expect(dashboard.metrics.length, rawList(cabinetRaw, 'metrics').length);
    expect(dashboard.messages.length, rawList(cabinetRaw, 'messages').length);
    expect(dashboard.links.length, rawList(cabinetRaw, 'links').length);
    expect(dashboard.actions.length, rawList(cabinetRaw, 'actions').length);
    expect(dashboard.api != null, cabinetRaw.containsKey('api'));

    // Лимиты формата не превышены самим примером.
    expect(
      dashboard.metrics.length,
      lessThanOrEqualTo(CabinetConstants.maxMetrics),
    );
    expect(
      dashboard.messages.length,
      lessThanOrEqualTo(CabinetConstants.maxMessages),
    );
    expect(
      dashboard.links.length,
      lessThanOrEqualTo(CabinetConstants.maxLinks),
    );
    expect(
      dashboard.actions.length,
      lessThanOrEqualTo(CabinetConstants.maxActions),
    );

    // Итоговый дашборд профиля совпадает с явным блоком.
    final resolved = CabinetDashboardResolver.resolve(sub);
    expect(resolved.links.length, dashboard.links.length);
  }

  void expectLinksPassPolicy(Map<String, dynamic> raw, Subscription sub) {
    final hosts = [Uri.parse(sub.update!.url).host];
    final cabinetRaw = raw['cabinet'] as Map<String, dynamic>;
    final urls = <String>[
      for (final l in rawList(cabinetRaw, 'links')) l['url'] as String,
      for (final a in rawList(cabinetRaw, 'actions'))
        if (a['url'] != null) a['url'] as String,
      for (final m in rawList(cabinetRaw, 'messages'))
        if (m['action'] != null)
          (m['action'] as Map<String, dynamic>)['url'] as String,
    ];
    expect(urls, isNotEmpty);
    for (final url in urls) {
      expect(
        SafeLinkPolicy.evaluate(url, trustedHosts: hosts),
        isNotNull,
        reason: 'ссылка из примера не прошла политику: $url',
      );
    }
    final dashboard = sub.cabinet!.dashboard!;
    for (final link in dashboard.links) {
      expect(SafeLinkPolicy.evaluate(link.url, trustedHosts: hosts), isNotNull);
    }
    if (dashboard.api != null) {
      expect(
        SafeLinkPolicy.trustedApiBase(
          dashboard.api!.baseUrl,
          trustedHosts: hosts,
        ),
        isNotNull,
        reason: 'api.base_url должен быть на домене подписки',
      );
    }
  }

  group('docs/examples/cabinet.minimal.json', () {
    test('разбирается, ничего не теряется, ссылки проходят политику', () async {
      final (:raw, :sub) = await load('cabinet.minimal.json');
      expectNothingLost(raw, sub);
      expectLinksPassPolicy(raw, sub);

      final d = sub.cabinet!.dashboard!;
      expect(d.metrics, hasLength(2));
      expect(d.metrics.first.type, CabinetMetricType.traffic);
      expect(d.metrics.first.limit, 0, reason: '0 = безлимит');
      expect(d.metrics.last.type, CabinetMetricType.devices);
      expect(d.metrics.last.used, 2);
      expect(d.metrics.last.limit, 5);
      expect(d.links, hasLength(1));
      expect(d.links.single.group, 'cabinet');
      expect(d.links.single.url, 'https://myvpn.example/cabinet');
      expect(d.status!.code, 'active');
    });
  });

  group('docs/examples/cabinet.full.json', () {
    test('разбирается, ничего не теряется, ссылки проходят политику', () async {
      final (:raw, :sub) = await load('cabinet.full.json');
      expectNothingLost(raw, sub);
      expectLinksPassPolicy(raw, sub);

      final d = sub.cabinet!.dashboard!;
      expect(d.metrics, hasLength(6));
      expect(d.messages, hasLength(3));
      expect(d.links, hasLength(8));
      expect(d.actions, hasLength(3));
      expect(d.api!.capabilities, hasLength(4));
      expect(d.api!.canManageDevices, isTrue);

      // Баланс — это плитка type=text, объявленная провайдером.
      final balance = d.metrics.firstWhere((m) => m.id == 'balance');
      expect(balance.type, CabinetMetricType.text);
      expect(balance.value!.resolve('ru'), '450 ₽');
      final referral = d.metrics.firstWhere((m) => m.id == 'referral');
      expect(referral.copyValue, 'FRIEND123');

      // Многоязычные тексты выбираются по языку.
      expect(d.title!.resolve('en'), 'Pro Unlimited');
      expect(d.status!.label!.resolve('ru'), 'Активен');
      expect(d.status!.tone, CabinetTone.success);

      // placement: home / profile / оба.
      expect(
        d.messagesFor('home').map((m) => m.id),
        ['welcome-2027', 'maintenance-2027-12'],
      );
      expect(
        d.messagesFor('profile').map((m) => m.id),
        ['maintenance-2027-12', 'profile-tip'],
      );
      expect(sub.providerMessageFor('ru'), contains('бета-тесте'));

      // Кнопки и группы ярлыков.
      expect(d.actions.first.type, CabinetActionType.openUrl);
      expect(d.actions.first.primary, isTrue);
      expect(d.actions[1].type, CabinetActionType.api);
      expect(d.actions[1].capability, 'devices.list');
      expect(
        d.links.map((l) => l.group).toSet(),
        CabinetConstants.linkGroups,
        reason: 'в примере представлены все 5 групп',
      );

      // Чужой домен требует подтверждения, домен подписки и t.me — нет.
      final hosts = [Uri.parse(sub.update!.url).host];
      final status = d.links.firstWhere((l) => l.id == 'status');
      expect(
        SafeLinkPolicy.evaluate(status.url, trustedHosts: hosts)!
            .needsConfirmation,
        isTrue,
      );
      final site = d.links.firstWhere((l) => l.id == 'site');
      expect(
        SafeLinkPolicy.evaluate(site.url, trustedHosts: hosts)!
            .needsConfirmation,
        isFalse,
      );
      final bot = d.links.firstWhere((l) => l.id == 'bot');
      expect(
        SafeLinkPolicy.evaluate(bot.url, trustedHosts: hosts)!
            .needsConfirmation,
        isFalse,
      );
    });

    test('отдельный трафик группы серверов: node_ids и hint', () async {
      final (:raw, :sub) = await load('cabinet.full.json');
      final d = sub.cabinet!.dashboard!;

      // Метрика с node_ids заявлена в самом файле и не потеряна парсером.
      final rawMetrics =
          rawList(raw['cabinet'] as Map<String, dynamic>, 'metrics');
      final rawGroup = rawMetrics.where((m) => m['node_ids'] != null).toList();
      expect(rawGroup, isNotEmpty, reason: 'в примере нет метрики с node_ids');
      expect(rawMetrics.any((m) => m['hint'] != null), isTrue);

      final group = d.metrics.where((m) => m.nodeIds.isNotEmpty).toList();
      expect(group, hasLength(rawGroup.length));
      final magic = group.single;
      expect(magic.id, 'magic');
      expect(magic.type, CabinetMetricType.traffic);
      expect(magic.icon, 'magic');
      expect(magic.label!.resolve('ru'), 'Волшебные серверы');
      expect(magic.hint!.resolve('en'), 'For servers with a separate quota');
      expect(
        magic.limit,
        greaterThan(0),
        reason: 'у отдельного лимита должен быть остаток',
      );
      expect(magic.used, lessThan(magic.limit));
      expect(magic.remaining, magic.limit - magic.used);
      expect(magic.isExhausted, isFalse);

      // node_ids ссылаются на существующие узлы подписки.
      final nodeIds = {
        for (final n in raw['nodes'] as List)
          (n as Map<String, dynamic>)['id'] as String,
      };
      expect(sub.nodes.map((n) => n.id).toSet(), nodeIds);
      for (final id in magic.nodeIds) {
        expect(nodeIds, contains(id), reason: 'node_ids: нет узла $id');
      }
      expect(magic.nodeIds, rawGroup.single['node_ids']);

      // Общий трафик тарифа (без node_ids) остаётся отдельной плиткой.
      final plan = d.metrics.firstWhere((m) => m.id == 'traffic');
      expect(plan.nodeIds, isEmpty);
    });

    test('круговой разбор toJson → fromJson сохраняет дашборд', () async {
      final (:raw, :sub) = await load('cabinet.full.json');
      final again = Subscription.fromJson(sub.toJson());
      final a = sub.cabinet!.dashboard!;
      final b = again.cabinet!.dashboard!;
      expect(b.metrics.length, a.metrics.length);
      expect(b.messages.length, a.messages.length);
      expect(b.links.length, a.links.length);
      expect(b.actions.length, a.actions.length);
      expect(b.api?.baseUrl, a.api?.baseUrl);
      expect(raw['cabinet'], isNotNull);
    });
  });

  group('docs/examples/cabinet.panel-headers.md', () {
    test('заголовки из примера разбираются в дашборд', () {
      // Windows checkout может отдать файл с CRLF: регексп рассчитан на `\n`.
      final md = File('test/fixtures/cabinet/cabinet.panel-headers.md')
          .readAsStringSync()
          .replaceAll('\r\n', '\n');
      final block = RegExp(r'```http\n([\s\S]*?)```').firstMatch(md)!.group(1)!;
      final headers = <String, String>{};
      for (final line in LineSplitter.split(block)) {
        final i = line.indexOf(':');
        if (i <= 0 || line.startsWith('HTTP/')) continue;
        headers[line.substring(0, i).trim().toLowerCase()] =
            line.substring(i + 1).trim();
      }
      for (final name in PanelHeadersMapper.knownHeaders) {
        expect(headers.containsKey(name), isTrue, reason: 'нет $name');
      }

      final d = PanelHeadersMapper.dashboardFrom(headers)!;
      expect(d.title!.resolve('ru'), 'MyVPN Pro');
      expect(d.metrics.single.type, CabinetMetricType.traffic);
      expect(d.metrics.single.used, 1073741824 + 5368709120);
      expect(d.metrics.single.limit, 107374182400);
      expect(d.expireAt!.toUtc().year, 2030);
      expect(d.links.map((l) => l.id), ['site', 'support']);
      expect(
        d.messages.single.text!.resolve('ru'),
        startsWith('Плановые работы 10 декабря'),
      );
    });
  });
}
