// Генерирует пару ключей Ed25519 для подписи манифеста обновлений Fetu.
//
// Запуск:
//   dart run tools/generate_update_key.dart --secret-out <файл>
//
// Приватный seed (строка UPDATE_SIGNING_KEY) записывается только в указанный
// файл и не печатается; файл должен быть защищён и не лежать в репозитории.
// Публичный ключ (base64) печатается и вписывается в
// lib/core/constants/update_trust_constants.dart.
//
// Для ротации нужны две пары: текущая (её seed в Secret) и запасная (seed
// хранится офлайн). Оба публичных ключа стоят в списке доверия приложения.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

Future<void> main(List<String> args) async {
  if (args.length != 2 || args[0] != '--secret-out' || args[1].trim().isEmpty) {
    stderr.writeln(
      'Использование: dart run tools/generate_update_key.dart '
      '--secret-out <файл>',
    );
    stderr.writeln(
      'Seed не печатается: файл должен быть защищён и не лежать в репозитории.',
    );
    exit(64);
  }
  final file = File(args[1]);
  final random = Random.secure();
  final seed = List<int>.generate(32, (_) => random.nextInt(256));
  final algorithm = Ed25519();
  final keyPair = await algorithm.newKeyPairFromSeed(seed);
  final publicKey = await keyPair.extractPublicKey();
  try {
    await file.create(exclusive: true, recursive: true);
    await file.writeAsString('${base64Encode(seed)}\n', flush: true);
  } on FileSystemException catch (error) {
    stderr.writeln('Не удалось создать файл ${file.path}: ${error.message}');
    exit(73);
  }
  stdout.writeln('Seed записан в ${file.path} (не печатается).');
  stdout.writeln('Публичный ключ для UpdateTrustConstants.publicKeysBase64:');
  stdout.writeln(base64Encode(publicKey.bytes));
}
