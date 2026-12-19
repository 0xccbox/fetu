// Подписывает update-manifest.json ключом из Secret UPDATE_SIGNING_KEY.
//
// Запуск:
//   UPDATE_SIGNING_KEY=<base64 seed> dart run tools/sign_update_manifest.dart \
//     release-assets/update-manifest.json release-assets/update-manifest.sig
//
// Подпись — Ed25519 над точными байтами файла (без канонизации), 64 сырых
// байта. Скрипт отказывается подписывать, если публичный ключ из seed не
// указан в UpdateTrustConstants.publicKeysBase64: приложение такую подпись
// всё равно отклонит.
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:fetu/core/constants/update_trust_constants.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln(
      'Использование: dart run tools/sign_update_manifest.dart '
      '<update-manifest.json> <update-manifest.sig>',
    );
    exit(64);
  }
  final manifestFile = File(args[0]);
  final signatureFile = File(args[1]);
  if (!manifestFile.existsSync()) {
    stderr.writeln('Файл манифеста не найден: ${manifestFile.path}');
    exit(66);
  }
  final seedRaw = Platform.environment['UPDATE_SIGNING_KEY']?.trim() ?? '';
  if (seedRaw.isEmpty) {
    stderr.writeln(
      'Не задан UPDATE_SIGNING_KEY: приватный seed кладётся в GitHub Secret, '
      'а не в репозиторий.',
    );
    exit(78);
  }
  final List<int> seed;
  try {
    seed = base64Decode(seedRaw);
  } on FormatException {
    stderr.writeln('UPDATE_SIGNING_KEY не является base64.');
    exit(65);
  }
  if (seed.length != 32) {
    stderr
        .writeln('UPDATE_SIGNING_KEY должен быть 32-байтовым seed (Ed25519).');
    exit(65);
  }
  final algorithm = Ed25519();
  final keyPair = await algorithm.newKeyPairFromSeed(seed);
  final publicKey = await keyPair.extractPublicKey();
  final publicBase64 = base64Encode(publicKey.bytes);
  if (!UpdateTrustConstants.publicKeysBase64.contains(publicBase64)) {
    stderr.writeln(
      'Публичный ключ из UPDATE_SIGNING_KEY ($publicBase64) не указан в '
      'UpdateTrustConstants.publicKeysBase64. Приложение отклонит такую '
      'подпись — сначала добавьте публичный ключ в константы.',
    );
    exit(65);
  }
  final message = await manifestFile.readAsBytes();
  final signature = await algorithm.sign(message, keyPair: keyPair);
  await signatureFile.parent.create(recursive: true);
  await signatureFile.writeAsBytes(signature.bytes, flush: true);
  stdout.writeln(
    'Подпись записана: ${signatureFile.path} '
    '(публичный ключ $publicBase64, ${message.length} байт манифеста)',
  );
}
