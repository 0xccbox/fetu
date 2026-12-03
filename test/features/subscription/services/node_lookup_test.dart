import 'package:fetu/features/subscription/models/subscription_node.dart';
import 'package:fetu/features/subscription/services/node_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/subscription_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('находит узел по идентичности, затем по уникальному id', () {
    final original = SubscriptionNode.fromJson(validNode(id: 'same'));
    final refreshed = SubscriptionNode.fromJson(validNode(id: 'same'));
    final unknown = SubscriptionNode.fromJson(validNode(id: 'other'));

    expect(NodeLookup.indexOf([original], original), 0);
    expect(NodeLookup.indexOf([refreshed], original), 0);
    expect(NodeLookup.indexOf([original, refreshed], unknown), -1);

    final duplicateTarget = SubscriptionNode.fromJson(validNode(id: 'same'));
    expect(
      NodeLookup.indexOf([original, refreshed], duplicateTarget),
      -1,
      reason: 'повторяющийся id не должен подсвечивать чужую карточку',
    );
    expect(NodeLookup.indexOf([original], null), -1);
  });
}
