import 'dart:convert';

import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('доверие обновлений держит две разные 32-байтовые Ed25519-точки', () {
    const raw = UpdateTrustConstants.publicKeysBase64;
    expect(raw, hasLength(2));
    final keys = raw.map(base64Decode).toList();
    for (final key in keys) {
      expect(key, hasLength(32));
    }
    expect(keys[0], isNot(equals(keys[1])));
  });
}
