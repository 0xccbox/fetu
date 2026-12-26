import 'dart:async';

import 'package:fetu/core/constants/diagnostics_constants.dart';
import 'package:fetu/core/network/heavy_traffic_probe.dart';
import 'package:fetu/core/network/probe_race.dart';
import 'package:fetu/features/diagnostics/services/real_delay_probe.dart';

/// Двухэтапная отменяемая проверка реального трафика туннеля.
///
/// 1) Если провайдер задал `heavy_check_urls`, сначала гоняются только они:
///    лёгкий `204`-ответ не может опередить и отменить тяжёлую проверку
///    «замершего» канала. Таймаут тяжёлого этапа ограничен бюджетом [timeout]
///    (на 3-секундной failover-пробе — до 2/3 бюджета, чтобы при недоступном
///    тяжёлом URL ещё осталось время на лёгкий откат).
/// 2) Только если все тяжёлые URL завершились неудачей (или их нет),
///    запускается отменяемая гонка лёгких `204`-проб.
///
/// Внешний [attempt] позволяет остановить оба этапа и отменить все активные
/// HTTP-запросы при истечении бюджета проверки.
Future<bool> probeTunnelTraffic({
  required Duration timeout,
  required List<Uri> heavyUrls,
  required List<Uri> healthCheckUrls,
  required HeavyTrafficProbe heavyProbe,
  required RealDelayProbe realDelayProbe,
  Duration stagger = probeRaceStagger,
  ProbeAttempt? attempt,
}) async {
  if (attempt?.isCancelled == true) return false;
  final stopwatch = Stopwatch()..start();
  if (heavyUrls.isNotEmpty) {
    final maxHeavy = timeout < DiagnosticsConstants.heavyProbeTimeout
        ? timeout
        : DiagnosticsConstants.heavyProbeTimeout;
    final heavyBudget = healthCheckUrls.isEmpty
        ? maxHeavy
        : Duration(
            milliseconds: (maxHeavy.inMilliseconds * 2) ~/ 3,
          );
    final heavyOk = await _runStage(
      urls: heavyUrls,
      timeout: heavyBudget,
      stagger: stagger,
      parentAttempt: attempt,
      launchUrl: (url, perUrlTimeout, child) =>
          heavyProbe.probe(url, perUrlTimeout, attempt: child),
    );
    if (heavyOk) return true;
  }
  if (attempt?.isCancelled == true || healthCheckUrls.isEmpty) return false;
  final remaining = timeout - stopwatch.elapsed;
  if (heavyUrls.isNotEmpty && remaining <= Duration.zero) return false;
  final lightTimeout = heavyUrls.isEmpty ? timeout : remaining;
  return _runStage(
    urls: healthCheckUrls,
    timeout: lightTimeout,
    stagger: stagger,
    parentAttempt: attempt,
    launchUrl: (url, perUrlTimeout, child) async =>
        await realDelayProbe.probeCancellable(url, perUrlTimeout, child) !=
        null,
  );
}

Future<bool> _runStage({
  required List<Uri> urls,
  required Duration timeout,
  required Duration stagger,
  required ProbeAttempt? parentAttempt,
  required Future<bool> Function(
    Uri url,
    Duration timeout,
    ProbeAttempt attempt,
  ) launchUrl,
}) async {
  if (urls.isEmpty || parentAttempt?.isCancelled == true) return false;
  final children = <ProbeAttempt>[];
  var stageDone = false;
  void cancelAll() {
    stageDone = true;
    for (final child in children) {
      child.cancel();
    }
  }

  parentAttempt?.onCancel(cancelAll);
  final result = await raceProbes<bool>(
    candidates: urls.length,
    stagger: stagger,
    launch: (index, child) {
      children.add(child);
      if (stageDone || parentAttempt?.isCancelled == true) {
        child.cancel();
        return Future<bool>.value(false);
      }
      return launchUrl(urls[index], timeout, child);
    },
    isSuccess: (value) => value == true,
  ).timeout(
    timeout,
    onTimeout: () {
      cancelAll();
      return false;
    },
  );
  cancelAll();
  return result == true;
}
