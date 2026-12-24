/// Выбор лучшего TCP-канала по результатам зондирования протоколов.
library;

import '../../../core/constants/server_constants.dart';
import '../../connection/models/server_node.dart';

/// Возвращает самый быстрый достижимый TCP-протокол из [supported].
///
/// При [requireSignificantlyFaster] выигрывает только TCP, который быстрее
/// первого TCP-канала как минимум на [ServerConstants.protocolLatencyAdvantageMs].
ProtocolType? pickBestReachableTcp(
  List<ProtocolType> supported,
  Map<ProtocolType, int> rtts, {
  required bool requireSignificantlyFaster,
}) {
  if (rtts.isEmpty) return null;
  ProtocolType? firstTcp;
  ProtocolType? fastestTcp;
  int? fastestMs;
  for (final protocol in supported) {
    if (!protocol.isTcp) continue;
    firstTcp ??= protocol;
    final ms = rtts[protocol];
    if (ms == null) continue;
    if (fastestMs == null || ms < fastestMs) {
      fastestMs = ms;
      fastestTcp = protocol;
    }
  }
  if (fastestTcp == null) return null;
  if (firstTcp != null && !rtts.containsKey(firstTcp)) return fastestTcp;
  if (!requireSignificantlyFaster) return fastestTcp;
  final firstMs = firstTcp != null ? rtts[firstTcp] : null;
  if (firstMs != null &&
      fastestMs != null &&
      firstMs - fastestMs >= ServerConstants.protocolLatencyAdvantageMs) {
    return fastestTcp;
  }
  return null;
}
