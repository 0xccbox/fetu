import 'package:fetu/features/connection/models/candidate_order.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:flutter_test/flutter_test.dart';

ServerNode _node(String door, ProtocolType protocol) => ServerNode(
      id: 'nl-1',
      name: 'Netherlands',
      countryCode: 'NL',
      address: '$door.example',
      protocol: protocol,
      config: const {'port': 8443},
      entryId: door,
    );

void main() {
  final hyA = _node('a', ProtocolType.hysteria2);
  final vA = _node('a', ProtocolType.vlessReality);
  final hyB = _node('b', ProtocolType.hysteria2);
  final vB = _node('b', ProtocolType.vlessReality);
  final candidates = [hyA, vA, hyB, vB];

  test('протоколы выбранной двери идут раньше других дверей', () {
    final ordered = CandidateOrder.byCurrentDoor(
      current: hyB,
      candidates: candidates,
    );

    expect(
      ordered.map((c) => '${c.entryId}:${c.protocol.name}'),
      ['b:hysteria2', 'b:vlessReality', 'a:hysteria2', 'a:vlessReality'],
    );
  });

  test('текущий протокол двери идёт первым, остальные — по исходному порядку',
      () {
    final ordered = CandidateOrder.byCurrentDoor(
      current: vA,
      candidates: candidates,
    );

    expect(
      ordered.map((c) => '${c.entryId}:${c.protocol.name}'),
      ['a:vlessReality', 'a:hysteria2', 'b:hysteria2', 'b:vlessReality'],
    );
  });

  test('исключённый кандидат не возвращается', () {
    final ordered = CandidateOrder.byCurrentDoor(
      current: vA,
      candidates: candidates,
      excludeCandidateKeys: {hyA.candidateKey},
    );

    expect(ordered.map((c) => c.entryId), ['a', 'b', 'b']);
    expect(
      ordered.map((c) => c.candidateKey),
      isNot(contains(hyA.candidateKey)),
    );
  });

  test('без дверей порядок: текущий первым, остальные как были', () {
    const first = ServerNode(
      id: 'n1',
      name: 'N1',
      countryCode: 'NL',
      address: 'first.example',
      protocol: ProtocolType.hysteria2,
      config: {'port': 1},
    );
    const second = ServerNode(
      id: 'n1',
      name: 'N1',
      countryCode: 'NL',
      address: 'second.example',
      protocol: ProtocolType.anytls,
      config: {'port': 2},
    );
    const third = ServerNode(
      id: 'n1',
      name: 'N1',
      countryCode: 'NL',
      address: 'third.example',
      protocol: ProtocolType.vlessReality,
      config: {'port': 3},
    );

    final ordered = CandidateOrder.byCurrentDoor(
      current: second,
      candidates: const [first, second, third],
    );

    expect(ordered.map((c) => c.address), [
      'second.example',
      'first.example',
      'third.example',
    ]);
  });
}
