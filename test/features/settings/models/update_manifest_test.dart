import 'dart:convert';
import 'dart:typed_data';

import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:fetu/features/settings/models/update_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _bytes({String? notesUrl, bool includeNotes = true}) {
  final map = <String, Object?>{
    'schema': UpdateTrustConstants.manifestSchema,
    'version': '1.2.0',
    'released_at': '2026-12-19T10:00:00Z',
    if (includeNotes)
      'notes_url':
          notesUrl ?? 'https://github.com/0xccbox/fetu/releases/tag/v1.2.0',
    'assets': [
      {
        'platform': 'android',
        'arch': 'arm64',
        'file': 'Fetu-v1.2.0-android-arm64.apk',
        'sha256': List<String>.filled(64, 'a').join(),
        'size': 1234,
        'urls': [
          'https://github.com/0xccbox/fetu/releases/download/'
              'v1.2.0/Fetu-v1.2.0-android-arm64.apk',
        ],
      },
    ],
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(map)));
}

void main() {
  test('notes_url официальной страницы релиза принимается', () {
    expect(UpdateManifest.tryParse(_bytes()), isNotNull);
  });

  test('notes_url не-HTTPS, чужого хоста или с параметрами отклоняется (C43)',
      () {
    for (final bad in [
      'http://github.com/0xccbox/fetu/releases/tag/v1.2.0',
      'https://evil.example/release',
      'https://github.com/another/fetu/releases/tag/v1.2.0',
      'https://github.com/0xccbox/fetu/releases/tag/v1.3.0',
      'https://github.com/0xccbox/fetu/releases/tag/v1.2.0?x=1',
      'https://github.com/0xccbox/fetu/releases/tag/v1.2.0#top',
      'https://user@github.com/0xccbox/fetu/releases/tag/v1.2.0',
      'javascript:alert(1)',
    ]) {
      expect(
        UpdateManifest.tryParse(_bytes(notesUrl: bad)),
        isNull,
        reason: bad,
      );
    }
    expect(UpdateManifest.tryParse(_bytes(includeNotes: false)), isNull);
  });
}
