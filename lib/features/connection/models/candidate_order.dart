/// Порядок кандидатов для live-переключения с учётом входных дверей.
library;

import 'server_node.dart';

/// Утилита собирает кандидатов так, чтобы текущая дверь шла первой.
abstract final class CandidateOrder {
  /// Текущий кандидат первым, затем протоколы его двери, затем остальные двери.
  ///
  /// Без `entries` все кандидаты имеют одну «дверь» (`entryId == null`),
  /// поэтому порядок совпадает с прежним: текущий первым, остальные как были.
  static List<ServerNode> byCurrentDoor({
    required ServerNode current,
    required List<ServerNode> candidates,
    Set<String> excludeCandidateKeys = const <String>{},
  }) {
    final door = current.entryId?.trim().toLowerCase() ?? '';
    final seen = <String>{};
    final result = <ServerNode>[];

    void add(ServerNode candidate) {
      if (excludeCandidateKeys.contains(candidate.candidateKey)) return;
      final key = '${candidate.id}|${candidate.candidateKey}';
      if (seen.add(key)) result.add(candidate);
    }

    add(current);
    for (final candidate in candidates) {
      final candidateDoor = candidate.entryId?.trim().toLowerCase() ?? '';
      if (candidateDoor == door) add(candidate);
    }
    for (final candidate in candidates) {
      add(candidate);
    }
    return List<ServerNode>.unmodifiable(result);
  }
}
