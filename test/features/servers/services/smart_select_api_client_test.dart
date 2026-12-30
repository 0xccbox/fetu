import 'package:fetu/features/servers/models/smart_select_api.dart';
import 'package:fetu/features/servers/services/smart_select_api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SmartSelectApiRequest request({String url = 'https://api.example/smart'}) =>
      SmartSelectApiRequest(
        url: url,
        candidates: const [
          SmartSelectCandidate(id: 'de-1', host: 'de.example.com'),
          SmartSelectCandidate(id: 'fr-1', host: 'fr.example.com'),
        ],
        networkKind: 'wifi',
        appVersion: 'test',
      );

  test('возвращает ответ обработчика и передаёт контекст запроса', () async {
    late SmartSelectApiRequest seen;
    final client = SmartSelectApiClient(
      handler: (request) async {
        seen = request;
        return const SmartSelectApiResponse(
          serverId: 'de-1',
          protocol: 'anytls',
          reasonText: 'Свободнее на 40%',
          ttl: Duration(seconds: 120),
        );
      },
    );

    final response = await client.select(request());
    expect(response?.serverId, 'de-1');
    expect(response?.protocol, 'anytls');
    expect(response?.reasonText, 'Свободнее на 40%');
    expect(seen.candidates.map((c) => c.id), ['de-1', 'fr-1']);
    expect(seen.networkKind, 'wifi');
  });

  test('внутри TTL ответ берётся из кэша без вызова обработчика', () async {
    var now = DateTime(2026, 12, 3, 12, 0);
    var calls = 0;
    final client = SmartSelectApiClient(
      clock: () => now,
      handler: (_) async {
        calls++;
        return const SmartSelectApiResponse(
          serverId: 'de-1',
          ttl: Duration(minutes: 5),
        );
      },
    );

    final first = await client.select(request());
    expect(calls, 1);
    expect(first?.serverId, 'de-1');

    now = now.add(const Duration(minutes: 4));
    final cached = await client.select(request());
    expect(calls, 1, reason: 'внутри TTL HTTP не выполняется');
    expect(cached?.serverId, 'de-1');

    now = now.add(const Duration(minutes: 2));
    final refreshed = await client.select(request());
    expect(calls, 2, reason: 'после истечения TTL — новый запрос');
    expect(refreshed?.serverId, 'de-1');
  });

  test('кэш разделяется по сети: смена сети обновляет рекомендацию', () async {
    final now = DateTime(2026, 12, 3, 12, 0);
    final calls = <String>[];
    final client = SmartSelectApiClient(
      clock: () => now,
      handler: (request) async {
        calls.add(request.networkKind);
        return SmartSelectApiResponse(
          serverId: request.networkKind == 'cellular' ? 'fr-1' : 'de-1',
          ttl: const Duration(minutes: 5),
        );
      },
    );

    final wifi = await client.select(request());
    expect(wifi?.serverId, 'de-1');

    const cellularRequest = SmartSelectApiRequest(
      url: 'https://api.example/smart',
      candidates: [
        SmartSelectCandidate(id: 'de-1', host: 'de.example.com'),
        SmartSelectCandidate(id: 'fr-1', host: 'fr.example.com'),
      ],
      networkKind: 'cellular',
      appVersion: 'test',
    );
    final cellular = await client.select(cellularRequest);
    expect(cellular?.serverId, 'fr-1');
    expect(calls, ['wifi', 'cellular']);
  });

  test('исключение обработчика — null (локальный скоринг)', () async {
    final client = SmartSelectApiClient(
      handler: (_) async => throw StateError('API down'),
    );
    expect(await client.select(request()), isNull);
  });

  test('ответ без ttl_sec кэшируется на дефолтный TTL (90 с)', () async {
    var now = DateTime(2026, 12, 3, 12, 0);
    var calls = 0;
    final client = SmartSelectApiClient(
      clock: () => now,
      handler: (_) async {
        calls++;
        return const SmartSelectApiResponse(serverId: 'de-1');
      },
    );

    await client.select(request());
    expect(calls, 1);

    now = now.add(const Duration(seconds: 89));
    await client.select(request());
    expect(calls, 1, reason: 'внутри дефолтного TTL — из кэша');

    now = now.add(const Duration(seconds: 2));
    await client.select(request());
    expect(calls, 2, reason: 'после дефолтного TTL — новый запрос');
  });

  test('ttl_sec: 0 — провайдер запретил кэширование', () async {
    var calls = 0;
    final client = SmartSelectApiClient(
      handler: (_) async {
        calls++;
        return const SmartSelectApiResponse(
          serverId: 'de-1',
          ttl: Duration.zero,
        );
      },
    );

    await client.select(request());
    await client.select(request());
    expect(calls, 2);
  });

  test('пустой server_id кэшируется коротко, без серии HTTP', () async {
    var now = DateTime(2026, 12, 3, 12, 0);
    var calls = 0;
    final client = SmartSelectApiClient(
      clock: () => now,
      handler: (_) async {
        calls++;
        return const SmartSelectApiResponse(serverId: '');
      },
    );

    expect((await client.select(request()))?.hasServer, isFalse);
    now = now.add(const Duration(seconds: 5));
    await client.select(request());
    expect(calls, 1, reason: 'короткий кэш «провайдер промолчал»');

    now = now.add(const Duration(seconds: 20));
    await client.select(request());
    expect(calls, 2, reason: 'после короткого TTL — повторный запрос');
  });

  test('ответ парсится из JSON провайдера (включая старый reason)', () {
    const legacy = SmartSelectApiResponse(serverId: '');
    expect(legacy.hasServer, isFalse);

    final parsed = SmartSelectApiResponse.fromJson(const {
      'server_id': ' de-1 ',
      'protocol': 'anytls',
      'reason': 'lowest_load',
      'ttl_sec': 60,
    });
    expect(parsed.serverId, 'de-1');
    expect(parsed.reasonText, 'lowest_load');
    expect(parsed.ttl, const Duration(seconds: 60));
  });

  test('кэш разделяется по currentServerId и очищается через clearCache',
      () async {
    var calls = 0;
    final client = SmartSelectApiClient(
      handler: (req) async {
        calls++;
        return SmartSelectApiResponse(
          serverId: req.currentServerId == 'de-1' ? 'fr-1' : 'de-1',
          ttl: const Duration(minutes: 5),
        );
      },
    );

    const reqA = SmartSelectApiRequest(
      url: 'https://api.example/smart',
      candidates: [
        SmartSelectCandidate(id: 'de-1', host: 'de.example.com'),
        SmartSelectCandidate(id: 'fr-1', host: 'fr.example.com'),
      ],
      networkKind: 'wifi',
      currentServerId: 'de-1',
      appVersion: 'test',
    );
    const reqB = SmartSelectApiRequest(
      url: 'https://api.example/smart',
      candidates: [
        SmartSelectCandidate(id: 'de-1', host: 'de.example.com'),
        SmartSelectCandidate(id: 'fr-1', host: 'fr.example.com'),
      ],
      networkKind: 'wifi',
      currentServerId: 'fr-1',
      appVersion: 'test',
    );

    expect((await client.select(reqA))?.serverId, 'fr-1');
    expect((await client.select(reqB))?.serverId, 'de-1');
    expect(calls, 2);

    await client.select(reqA);
    expect(calls, 2);

    client.clearCache();
    await client.select(reqA);
    expect(calls, 3);
  });
}
