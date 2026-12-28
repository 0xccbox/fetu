import 'dart:async';

import 'package:fetu/core/constants/update_trust_constants.dart';
import 'package:fetu/features/settings/models/update_manifest.dart';
import 'package:fetu/features/settings/services/signed_manifest_source.dart';

/// Управляемый источник «подписанных» метаданных для тестов контроллера и UI.
///
/// Настоящая проверка Ed25519 покрыта отдельными тестами
/// `signed_manifest_source_test.dart` и `app_update_checker_signed_test.dart`;
/// здесь важно управлять тем, когда и какой манифест вернётся.
class ScriptedManifestSource extends SignedManifestSource {
  ScriptedManifestSource(this._handler)
      : super(fetchBytes: (_, __) async => null);

  final Future<UpdateManifest?> Function() _handler;

  /// Сколько раз запрашивали последний манифест.
  int calls = 0;

  @override
  Future<UpdateManifest?> fetchLatest({
    required String currentVersion,
    DateTime? lastSeenReleasedAt,
  }) {
    calls++;
    return _handler();
  }
}

/// Манифест для тестов без сетевой загрузки и подписи.
UpdateManifest testManifest({
  String version = '1.9.0',
  String? notesUrl,
  DateTime? releasedAt,
}) =>
    UpdateManifest(
      schema: UpdateTrustConstants.manifestSchema,
      version: version,
      releasedAt: releasedAt ?? DateTime.utc(2026, 12, 20, 10),
      notesUrl:
          notesUrl ?? 'https://github.com/0xccbox/fetu/releases/tag/v$version',
      assets: const <UpdateManifestAsset>[],
    );
