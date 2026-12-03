import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;
import '../../settings/models/ui_experience_mode.dart';
import '../models/subscription_node.dart';
import 'node_protocol_selector.dart';
import 'server_selection_tile.dart';

/// Карточка сервера и отдельный выбор канала подключения под ней.
///
/// Вынесено из [ServerSelectionTile], чтобы тап по карточке выбирал сервер,
/// даже когда у узла есть чипы протоколов.
class ServerEntry extends StatelessWidget {
  /// Создаёт карточку узла с опциональным выбором протокола.
  const ServerEntry({
    super.key,
    required this.node,
    required this.active,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.latencyMs,
    this.focusNode,
    this.protocols = const <ProtocolType>[],
    this.selectedProtocol,
    this.onProtocolSelected,
    this.busy = false,
    this.mode = UiExperienceMode.simple,
  });

  /// Узел из текущей подписки.
  final SubscriptionNode node;

  /// Туннель установлен на этом узле.
  final bool active;

  /// Узел выбран для будущего подключения.
  final bool selected;

  /// Выбирает узел; null при переходном состоянии туннеля.
  final VoidCallback? onTap;

  /// Дополнительная подпись под названием узла.
  final String? subtitle;

  /// Кэшированная задержка узла (мс).
  final int? latencyMs;

  /// Опциональный фокус первой карточки.
  final FocusNode? focusNode;

  /// Поддерживаемые протоколы узла для выбора канала.
  final List<ProtocolType> protocols;

  /// Выбранный протокол; null — автоматический режим.
  final ProtocolType? selectedProtocol;

  /// Сохраняет выбор канала; null — выбор недоступен.
  final ValueChanged<ProtocolType?>? onProtocolSelected;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Режим интерфейса для названий протоколов.
  final UiExperienceMode mode;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ServerSelectionTile(
            node: node,
            active: active,
            selected: selected,
            onTap: onTap,
            subtitle: subtitle,
            latencyMs: latencyMs,
            focusNode: focusNode,
            busy: busy,
          ),
          if (protocols.length > 1)
            NodeProtocolSelector(
              protocols: protocols,
              selected: selectedProtocol,
              onSelected: onProtocolSelected,
              mode: mode,
            ),
        ],
      );
}
