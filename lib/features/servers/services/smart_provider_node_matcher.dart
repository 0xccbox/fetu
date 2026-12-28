part of 'smart_node_scorer.dart';

/// Узел, соответствующий [serverId] в ответе провайдера.
///
/// Обычно это один узел. Если id повторяется (например, два провайдера или
/// дубликаты в подписке), берём лучший по рейтингу, а при равенстве — с
/// меньшим адресом и именем: выбор не зависит от порядка входа (C13).
ServerInfo? _matchProviderNode(
  List<ServerInfo> scored,
  String id,
) {
  final matches = [
    for (final info in scored)
      if (info.id == id) info,
  ];
  if (matches.isEmpty) return null;
  if (matches.length == 1) return matches.single;
  matches.sort((a, b) {
    final byRank = SmartSelectionRanking.compare(a, b);
    if (byRank != 0) return byRank;
    final byAddress =
        (a.node.primaryAddress ?? '').compareTo(b.node.primaryAddress ?? '');
    if (byAddress != 0) return byAddress;
    return a.node.name.compareTo(b.node.name);
  });
  return matches.first;
}
