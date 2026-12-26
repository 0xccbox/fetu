import 'package:fetu/core/di/sl.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/services/vpn_connection_service.dart';
import 'package:fetu/features/servers/controllers/server_list_controller.dart';

/// Записывает подтверждённое подключение узла в память сети.
///
/// Вызывается и при подъёме туннеля, и при живой смене узла/канала (там
/// состояние `connected → connected` в поток не попадает). Повторы одного и
/// того же узла схлопывает окно дедупликации в `ConnectionOutcomeRecorder`,
/// поэтому два источника не накручивают текущему серверу бонус надёжности.
void recordTunnelNodeSuccess(VpnConnectionService service, ServerNode node) {
  if (!sl.isRegistered<ServerListController>()) return;
  sl<ServerListController>().recordConnectionSuccess(
    protocol: node.protocol,
    relayId: service.currentRelayNode?.id,
    nodeId: node.id,
    nodeAddress: node.address,
  );
}
