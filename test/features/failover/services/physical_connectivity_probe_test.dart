import 'dart:async';
import 'dart:io';

import 'package:fetu/core/constants/failover_constants.dart';
import 'package:fetu/features/failover/models/probe_point.dart';
import 'package:fetu/features/failover/services/physical_connectivity_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pointA = (host: '1.1.1.1', port: 443);
  const pointB = (host: '8.8.8.8', port: 443);
  const ownerPoint = (host: 'probe.example.com', port: 443);

  PhysicalConnectivityProbe build({
    required Future<bool?> Function(ProbePoint point) probe,
    Future<bool?> Function()? system,
    Future<bool> Function()? captive,
    List<ProbePoint> provider = const <ProbePoint>[],
    List<ProbePoint> network = const <ProbePoint>[pointA, pointB],
    Duration timeout = const Duration(milliseconds: 50),
  }) =>
      PhysicalConnectivityProbe(
        probePoint: (point, _) => probe(point),
        systemState: system ?? () async => null,
        captivePortal: captive,
        providerPoints: () => provider,
        networkPoints: network,
        timeout: timeout,
        systemTimeout: const Duration(milliseconds: 50),
      );

  group('PhysicalConnectivityProbe', () {
    test('слой 1: ответила одна сетевая точка — дальше не опрашиваем',
        () async {
      var systemCalls = 0;
      var ownerCalls = 0;
      final probe = build(
        probe: (point) async {
          if (point == ownerPoint) ownerCalls++;
          return point == pointB;
        },
        system: () async {
          systemCalls++;
          return null;
        },
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isTrue);
      expect(systemCalls, 0);
      expect(ownerCalls, 0);
    });

    test('слой 2: сетевые точки молчат, ОС подтвердила интернет', () async {
      var ownerCalls = 0;
      final probe = build(
        probe: (point) async {
          if (point == ownerPoint) ownerCalls++;
          return false;
        },
        system: () async => true,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isTrue);
      expect(ownerCalls, 0);
    });

    test('слой 3: точка владельца отвечает, когда сеть и ОС не подтвердили',
        () async {
      final probe = build(
        probe: (point) async => point == ownerPoint,
        system: () async => null,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isTrue);
    });

    test('ОС говорит «сети нет», но точка владельца отвечает — интернет есть',
        () async {
      // Реальное TCP-соединение сильнее флагов системы: иначе отрицательный
      // ответ ОС снова дал бы «зелёный» мёртвый туннель.
      final probe = build(
        probe: (point) async => point == ownerPoint,
        system: () async => false,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isTrue);
    });

    test('никто не ответил, ОС: физической сети нет — false', () async {
      final probe = build(
        probe: (_) async => false,
        system: () async => false,
      );

      expect(await probe.check(), isFalse);
    });

    test('точки молчат, ОС не подтвердила выход — честный false', () async {
      final probe = build(
        probe: (_) async => false,
        system: () async => null,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isFalse);
    });

    test('зонды недоступны и ОС не знает — null, а не «интернета нет»',
        () async {
      final probe = build(
        probe: (_) async => null,
        system: () async => null,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isNull);
    });

    test('сбой зонда и сбой чтения ОС не роняют проверку', () async {
      final probe = build(
        probe: (_) async => throw StateError('native probe failed'),
        system: () async => throw StateError('no connectivity manager'),
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isNull);
    });

    test('зависший зонд не блокирует проверку', () async {
      final probe = PhysicalConnectivityProbe(
        probePoint: (point, _) => point == pointA
            ? Completer<bool?>().future
            : Future<bool?>.value(false),
        systemState: () async => null,
        networkPoints: const <ProbePoint>[pointA, pointB],
        timeout: const Duration(milliseconds: 20),
      );

      expect(await probe.check(), isFalse);
    });

    test('зависшее чтение ОС не блокирует проверку', () async {
      // Канал может не ответить: без предела проверка ждала бы вечно и не
      // эскалировала, и не переносила окно — «тихая смерть» вернулась бы.
      final probe = PhysicalConnectivityProbe(
        probePoint: (point, _) => Future<bool?>.value(false),
        systemState: () => Completer<bool?>().future,
        providerPoints: () => const <ProbePoint>[ownerPoint],
        networkPoints: const <ProbePoint>[pointA],
        timeout: const Duration(milliseconds: 20),
        systemTimeout: const Duration(milliseconds: 20),
      );

      expect(await probe.check(), isFalse);
    });

    test('портал авторизации: точки не опрашиваются, интернета нет', () async {
      // Портал перехватывает любое TCP-соединение: ответ точки не означает
      // интернет. До входа в сеть туннель не рвём.
      var probeCalls = 0;
      final probe = build(
        probe: (_) async {
          probeCalls++;
          return true;
        },
        system: () async => true,
        captive: () async => true,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isFalse);
      expect(probeCalls, 0);
    });

    test('зависшая проверка портала не блокирует проверку', () async {
      final probe = PhysicalConnectivityProbe(
        probePoint: (point, _) => Future<bool?>.value(true),
        systemState: () async => null,
        captivePortal: () => Completer<bool>().future,
        networkPoints: const <ProbePoint>[pointA],
        timeout: const Duration(milliseconds: 20),
        systemTimeout: const Duration(milliseconds: 20),
      );

      expect(await probe.check(), isTrue);
    });

    test('сбой проверки портала не роняет проверку', () async {
      final probe = build(
        probe: (point) async => point == pointA,
        captive: () async => throw StateError('no connectivity manager'),
      );

      expect(await probe.check(), isTrue);
    });

    test('пустой список точек владельца не ломает проверку', () async {
      final probe = build(
        probe: (_) async => false,
        system: () async => null,
      );

      expect(await probe.check(), isFalse);
    });

    test('зонд, отдающий Future<bool> во время выполнения, не теряет ответ',
        () async {
      // Ловушка `Future.timeout`: его `onTimeout` типизируется по runtime-типу
      // future. `() async => true` отдаёт `Future<bool>`, и `onTimeout: () =>
      // null` падает с ошибкой типа — «интернет есть» превращалось в null.
      final probe = build(probe: (point) async => point == pointA);

      expect(await probe.check(), isTrue);
    });

    test('точка владельца молчит — это не «интернета нет»', () async {
      // На iOS и настольных ОС домен разрешается системным резолвером, то есть
      // через мёртвый туннель, и ответить не может в принципе. Недоступность
      // точки владельца означает лишь, что домен заблокирован или панель
      // лежит — интернет при этом может быть.
      final probe = build(
        probe: (point) async => point == ownerPoint ? false : null,
        system: () async => null,
        provider: const <ProbePoint>[ownerPoint],
      );

      expect(await probe.check(), isNull);
    });

    test('таймаут из вызова передаётся зонду и ограничивает проверку',
        () async {
      final seen = <Duration>[];
      final probe = PhysicalConnectivityProbe(
        probePoint: (point, timeout) {
          seen.add(timeout);
          return Completer<bool?>().future;
        },
        systemState: () async => null,
        networkPoints: const <ProbePoint>[pointA],
        timeout: const Duration(seconds: 30),
      );

      final started = DateTime.now();
      expect(
        await probe.check(timeout: const Duration(milliseconds: 20)),
        isNull,
      );
      expect(seen, const <Duration>[Duration(milliseconds: 20)]);
      expect(
        DateTime.now().difference(started),
        lessThan(const Duration(seconds: 2)),
      );
    });

    test('опоздавший ответ зонда не ломает уже завершённую проверку', () async {
      // Ответ приходит после предела: результат проверки уже определён. Без
      // защиты от двойного завершения здесь вылетела бы «Bad state: Future
      // already completed» — и она не должна пройти мимо тестов.
      final lateAnswer = Completer<bool?>();
      final probe = PhysicalConnectivityProbe(
        probePoint: (point, _) =>
            point == pointA ? lateAnswer.future : Future<bool?>.value(null),
        systemState: () async => null,
        networkPoints: const <ProbePoint>[pointA, pointB],
        timeout: const Duration(milliseconds: 20),
      );

      expect(await probe.check(), isNull);

      lateAnswer.complete(false);
      // Даём опоздавшему ответу дойти до обработчика: необработанная ошибка
      // в этой зоне провалит тест.
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    test('встроенные точки — независимые операторы, не домены', () {
      const points = FailoverConstants.referenceProbePoints;
      expect(points.length, greaterThanOrEqualTo(4));
      expect(points.map((p) => p.host).toSet().length, points.length);
      for (final point in points) {
        expect(
          InternetAddress.tryParse(point.host),
          isNotNull,
          reason: point.host,
        );
        expect(point.port, 443);
      }
    });
  });
}
