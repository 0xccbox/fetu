import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;
import '../../settings/models/ui_experience_mode.dart';
import '../models/subscription_node.dart';
import 'node_protocol_menu.dart';
import 'server_selection_tile.dart';

/// Карточка сервера с компактным меню выбора канала.
///
/// Меню канала показывается только в расширенном режиме у узлов с двумя
/// и более протоколами и раскрывается прямо на карточке (без чипов и
/// отдельного экрана). Простой режим — чистая карточка без протокольного
/// UI.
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
    this.actualProtocol,
    this.onProtocolSelected,
    this.busy = false,
    this.mode = UiExperienceMode.simple,
    this.displayName,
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

  /// Протокол, которым узел фактически работает сейчас; null, если узел
  /// не активен. Показывается на «язычке» карточки.
  final ProtocolType? actualProtocol;

  /// Сохраняет выбор канала; null — выбор недоступен.
  final ValueChanged<ProtocolType?>? onProtocolSelected;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Режим интерфейса: меню канала доступно только в расширенном.
  final UiExperienceMode mode;

  /// Готовое отображаемое имя (различение одноимённых узлов).
  final String? displayName;

  @override
  Widget build(BuildContext context) => ServerSelectionTile(
        node: node,
        active: active,
        selected: selected,
        onTap: onTap,
        subtitle: subtitle,
        latencyMs: latencyMs,
        focusNode: focusNode,
        busy: busy,
        displayName: displayName,
        trailing: _menuIfVisible,
      );

  /// Меню канала в расширенном режиме для мульти-протокольных узлов.
  Widget? get _menuIfVisible {
    if (mode != UiExperienceMode.advanced || protocols.length < 2) return null;
    return NodeProtocolMenu(
      protocols: protocols,
      selected: selectedProtocol,
      actual: actualProtocol,
      onSelected: onProtocolSelected,
    );
  }
}
