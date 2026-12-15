import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/node_channel.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../models/subscription_node.dart';
import 'node_protocol_menu.dart';
import 'server_location.dart' show serverDisplayName;
import 'server_selection_tile.dart';

/// Строка сервера: интерактивный выбор канала (2+) или тихая подпись (1 канал).
///
/// Отображается одинаково в простом и расширенном режимах. Канал — это
/// протокол + транспорт, поэтому `Reality XHTTP` и `VLESS Reality` видны
/// отдельно, а при одном канале имя канала выводится справа без ложной кнопки.
class ServerEntry extends StatelessWidget {
  /// Создаёт карточку узла с опциональным выбором канала.
  const ServerEntry({
    super.key,
    required this.node,
    required this.active,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.focusNode,
    this.channels = const <NodeChannel>[],
    this.selectedChannel,
    this.actualChannel,
    this.onChannelSelected,
    this.busy = false,
    this.mode = UiExperienceMode.simple,
    this.displayName,
    this.position = ServerRowPosition.middle,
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

  /// Опциональный фокус первой карточки.
  final FocusNode? focusNode;

  /// Поддерживаемые каналы узла для выбора.
  final List<NodeChannel> channels;

  /// Выбранный канал; null — автоматический режим.
  final NodeChannel? selectedChannel;

  /// Канал, которым узел фактически работает сейчас; null, если узел
  /// не активен. Показывается на «язычке» карточки.
  final NodeChannel? actualChannel;

  /// Сохраняет выбор канала; null — выбор недоступен.
  final ValueChanged<NodeChannel?>? onChannelSelected;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Режим интерфейса для человеческих/технических названий каналов.
  final UiExperienceMode mode;

  /// Готовое отображаемое имя (различение одноимённых узлов).
  final String? displayName;

  /// Положение строки в группе серверов.
  final ServerRowPosition position;

  @override
  Widget build(BuildContext context) {
    final singleLabel = channels.length == 1
        ? UxTerminologyTranslator.channelLabel(
            AppLocalizations.of(context)!,
            mode,
            channels.single,
          )
        : null;
    return ServerSelectionTile(
      node: node,
      active: active,
      selected: selected,
      onTap: onTap,
      subtitle: subtitle,
      focusNode: focusNode,
      busy: busy,
      displayName: displayName,
      trailing: _menuIfVisible,
      trailingLabel: singleLabel,
      position: position,
    );
  }

  /// Бейдж выбора канала для узлов с двумя и более каналами.
  Widget? get _menuIfVisible {
    if (channels.length < 2) return null;
    return NodeProtocolMenu(
      nodeName: displayName ?? serverDisplayName(node),
      channels: channels,
      selected: selectedChannel,
      actual: actualChannel,
      mode: mode,
      onSelected: onChannelSelected,
    );
  }
}
