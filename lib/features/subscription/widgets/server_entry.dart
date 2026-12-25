import 'package:material_ui/material_ui.dart';

import '../../connection/models/node_channel.dart';
import '../../servers/models/server_health.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../models/subscription_node.dart';
import 'node_protocol_menu.dart';
import 'server_location.dart' show serverDisplayName;
import 'server_selection_tile.dart';

/// Строка сервера: интерактивный выбор канала (2+) или тихая подпись (1 канал).
///
/// Отображается одинаково для всех узлов. Канал — это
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
    this.displayName,
    this.health,
    this.position = ServerRowPosition.middle,
    this.rowAnchorKey,
    this.protocolAnchorKey,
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

  /// Готовое отображаемое имя (различение одноимённых узлов).
  final String? displayName;

  /// Результат проверки доступности сервера; null — не показывать точку.
  final ServerHealthResult? health;

  /// Положение строки в группе серверов.
  final ServerRowPosition position;

  /// Необязательный якорь строки для всплывающей подсказки тура.
  final GlobalKey? rowAnchorKey;

  /// Необязательный якорь капсулы выбора протокола для всплывающей подсказки.
  final GlobalKey? protocolAnchorKey;

  @override
  Widget build(BuildContext context) {
    final singleLabel = channels.length == 1
        ? UxTerminologyTranslator.channelLabel(channels.single)
        : null;
    final tile = ServerSelectionTile(
      node: node,
      active: active,
      selected: selected,
      onTap: onTap,
      subtitle: subtitle,
      focusNode: focusNode,
      busy: busy,
      displayName: displayName,
      trailing: _menuIfVisible(context),
      trailingLabel: singleLabel,
      health: health,
      position: position,
    );
    return rowAnchorKey == null
        ? tile
        : KeyedSubtree(key: rowAnchorKey, child: tile);
  }

  /// Бейдж выбора канала для узлов с двумя и более каналами.
  Widget? _menuIfVisible(BuildContext context) {
    if (channels.length < 2) return null;
    final languageCode = Localizations.localeOf(context).languageCode;
    final menu = NodeProtocolMenu(
      nodeName:
          displayName ?? serverDisplayName(node, languageCode: languageCode),
      channels: channels,
      selected: selectedChannel,
      actual: actualChannel,
      onSelected: onChannelSelected,
    );
    return protocolAnchorKey == null
        ? menu
        : KeyedSubtree(key: protocolAnchorKey, child: menu);
  }
}
