import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'key_value_storage.dart';

/// Сериализует обращения к одному защищённому хранилищу ОС.
/// На Windows плагин перезаписывает общий файл даже при изменении одного ключа.
final class SerializedSecureStorage implements KeyValueStorage {
  /// Принимает платформенное хранилище с общими параметрами для всех ключей.
  ///
  /// [platformReset] — нативный сброс хранилища (Android), если плагин не
  /// может прочитать повреждённый ключ Keystore.
  SerializedSecureStorage(
    this._storage, {
    Duration operationTimeout = const Duration(seconds: 5),
    Future<bool> Function()? platformReset,
  })  : _operationTimeout = operationTimeout,
        _platformReset = platformReset;

  final FlutterSecureStorage _storage;
  final Duration _operationTimeout;
  final Future<bool> Function()? _platformReset;
  Future<void> _tail = Future<void>.value();

  /// Выполняет группу операций без параллельного доступа к платформенному файлу.
  Future<T> run<T>(Future<T> Function(FlutterSecureStorage) operation) {
    var expired = false;
    final running = _tail.then((_) {
      if (expired) {
        throw TimeoutException('Secure storage is busy', _operationTimeout);
      }
      return operation(_storage);
    });
    // A platform invocation can still be running after the caller times out.
    _tail = running.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return running.timeout(
      _operationTimeout,
      onTimeout: () {
        expired = true;
        throw TimeoutException('Secure storage timed out', _operationTimeout);
      },
    );
  }

  @override
  Future<String?> read({required String key}) =>
      run((storage) => storage.read(key: key));

  @override
  Future<void> write({required String key, required String value}) =>
      run((storage) => storage.write(key: key, value: value));

  @override
  Future<void> delete({required String key}) =>
      run((storage) => storage.delete(key: key));

  /// Удаляет все записи из защищённого хранилища (при полном сбросе приложения).
  Future<void> deleteAll() => run((storage) async {
        final reset = _platformReset;
        if (reset != null) {
          try {
            if (await reset()) return;
          } on Object {
            // Падение нативного сброса — пробуем штатный путь плагина.
          }
        }
        await storage.deleteAll();
      });
}
