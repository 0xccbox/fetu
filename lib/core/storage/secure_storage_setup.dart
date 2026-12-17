/// Общие параметры защищённого хранилища и его аварийный сброс до старта DI.
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../platform/secure_storage_channel.dart';

/// Единые параметры хранилища секретов для всего приложения.
const fetuSecureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(encryptedSharedPreferences: true),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

/// Стирает защищённое хранилище, когда DI ещё не поднят.
Future<bool> resetProtectedStorageOnStartup() async {
  if (await resetAndroidSecureStorage()) return true;
  try {
    await fetuSecureStorage.deleteAll();
    return true;
  } on Object {
    return false;
  }
}
