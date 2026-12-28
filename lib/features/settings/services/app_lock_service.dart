/// Хранит и проверяет PIN приложения: только солёный хеш Argon2id в защищённом
/// хранилище ОС (не в Hive и не в логах).
library;

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../../core/constants/app_lock_constants.dart';
import '../../../core/storage/key_value_storage.dart';
import '../models/app_lock_state.dart';

/// Сервис блокировки: настройки в обычном хранилище, хеш PIN — в защищённом.
class AppLockService {
  /// Создаёт сервис поверх защищённого и обычного хранилищ.
  AppLockService({
    required KeyValueStorage secureStorage,
    required KeyValueStorage settingsStorage,
    Random? random,
  })  : _secure = secureStorage,
        _settings = settingsStorage,
        _random = random ?? Random.secure();

  final KeyValueStorage _secure;
  final KeyValueStorage _settings;
  final Random _random;

  /// Загружает настройки блокировки (без PIN).
  ///
  /// Отсутствие записи — значения по умолчанию. Ошибка чтения или
  /// повреждённый JSON — исключение: контроллер обязан остаться fail-closed и
  /// не снимать PIN молча.
  Future<AppLockSettings> loadSettings() async {
    final raw = await _settings.read(
      key: AppLockConstants.settingsStorageKey,
    );
    if (raw == null) return const AppLockSettings();
    final parsed = AppLockSettings.tryFromJsonString(raw);
    if (parsed == null) {
      throw const FormatException('Invalid app lock settings');
    }
    return parsed;
  }

  /// Загружает число неудачных попыток с прошлых запусков.
  ///
  /// Ошибка чтения пробрасывается: вызывающий обязан отличить «попыток не
  /// было» от «хранилище недоступно» и не сбрасывать антибрутфорс в ноль.
  Future<int> loadFailedAttempts() async {
    final raw = await _settings.read(
      key: AppLockConstants.failedAttemptsStorageKey,
    );
    return int.tryParse(raw?.trim() ?? '') ?? 0;
  }

  /// Сохраняет число неудачных попыток (без PIN и других секретов).
  Future<void> saveFailedAttempts(int failedAttempts) => _settings.write(
        key: AppLockConstants.failedAttemptsStorageKey,
        value: '$failedAttempts',
      );

  /// Загружает момент окончания задержки после ошибок.
  ///
  /// Ошибка чтения пробрасывается (см. [loadFailedAttempts]).
  Future<DateTime?> loadRetryAt() async {
    final raw = await _settings.read(
      key: AppLockConstants.retryAtStorageKey,
    );
    final millis = int.tryParse(raw?.trim() ?? '');
    return millis == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  /// Сохраняет момент окончания задержки (или очищает его).
  Future<void> saveRetryAt(DateTime? retryAt) => _settings.write(
        key: AppLockConstants.retryAtStorageKey,
        value:
            retryAt == null ? '' : '${retryAt.toUtc().millisecondsSinceEpoch}',
      );

  /// Сохраняет настройки блокировки.
  Future<void> saveSettings(AppLockSettings settings) => _settings.write(
        key: AppLockConstants.settingsStorageKey,
        value: settings.toJsonString(),
      );

  /// Задан ли PIN (валидная запись в защищённом хранилище).
  ///
  /// Ошибка чтения защищённого хранилища пробрасывается: «не смогли
  /// прочитать» — не то же самое, что «PIN не задан». Иначе разовый сбой
  /// Keystore отключал бы повторную блокировку приложения.
  Future<bool> hasPin() async {
    final raw = await _secure.read(key: AppLockConstants.pinStorageKey);
    return raw != null && _PinRecord.tryParse(raw) != null;
  }

  /// Задаёт новый PIN: случайная соль + Argon2id-хеш.
  ///
  /// Throws: [ArgumentError], если формат PIN неверный. Само значение PIN в
  /// текст ошибки и журналы не попадает.
  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('PIN must be 4 to 8 digits');
    }
    final salt = List<int>.generate(
      AppLockConstants.saltBytes,
      (_) => _random.nextInt(256),
    );
    final record = await _PinRecord.create(pin, salt);
    await _secure.write(
      key: AppLockConstants.pinStorageKey,
      value: record.toJsonString(),
    );
  }

  /// Удаляет хеш PIN из защищённого хранилища.
  Future<void> clearPin() => _secure.delete(
        key: AppLockConstants.pinStorageKey,
      );

  /// Проверяет PIN за постоянное время.
  ///
  /// Отсутствующая или повреждённая запись — `false`; ошибка чтения
  /// защищённого хранилища пробрасывается, чтобы не считать её неверным PIN.
  Future<bool> verifyPin(String pin) async {
    if (!isValidPin(pin)) return false;
    final raw = await _secure.read(key: AppLockConstants.pinStorageKey);
    final record = raw == null ? null : _PinRecord.tryParse(raw);
    if (record == null) return false;
    final derived = await record.derive(pin);
    return _constantTimeEquals(derived, record.hash);
  }
}

class _PinRecord {
  const _PinRecord({
    required this.memory,
    required this.iterations,
    required this.parallelism,
    required this.salt,
    required this.hash,
  });

  static const int _version = 1;
  static const String _kdf = 'argon2id';
  static const int _maxMemoryKib = 64 * 1024;
  static const int _maxIterations = 10;
  static const int _maxParallelism = 4;

  final int memory;
  final int iterations;
  final int parallelism;
  final List<int> salt;
  final List<int> hash;

  static Future<_PinRecord> create(String pin, List<int> salt) async {
    const empty = <int>[];
    final base = _PinRecord(
      memory: AppLockConstants.argonMemoryKib,
      iterations: AppLockConstants.argonIterations,
      parallelism: AppLockConstants.argonParallelism,
      salt: salt,
      hash: empty,
    );
    final derived = await base.derive(pin);
    return _PinRecord(
      memory: base.memory,
      iterations: base.iterations,
      parallelism: base.parallelism,
      salt: salt,
      hash: derived,
    );
  }

  Future<List<int>> derive(String pin) async {
    final algorithm = Argon2id(
      memory: memory,
      iterations: iterations,
      parallelism: parallelism,
      hashLength: AppLockConstants.hashBytes,
    );
    final key = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  String toJsonString() => jsonEncode({
        'v': _version,
        'kdf': _kdf,
        'memory': memory,
        'iterations': iterations,
        'parallelism': parallelism,
        'salt': base64Encode(salt),
        'hash': base64Encode(hash),
      });

  static _PinRecord? tryParse(String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      if (map['v'] != _version || map['kdf'] != _kdf) return null;
      final memory = map['memory'];
      final iterations = map['iterations'];
      final parallelism = map['parallelism'];
      final saltRaw = map['salt'];
      final hashRaw = map['hash'];
      if (memory is! int ||
          memory < 8 ||
          memory > _maxMemoryKib ||
          memory < 8 * (parallelism is int ? parallelism : 1)) {
        return null;
      }
      if (iterations is! int || iterations < 1 || iterations > _maxIterations) {
        return null;
      }
      if (parallelism is! int ||
          parallelism < 1 ||
          parallelism > _maxParallelism) {
        return null;
      }
      if (saltRaw is! String || hashRaw is! String) return null;
      final salt = base64Decode(saltRaw);
      final hash = base64Decode(hashRaw);
      if (salt.length < AppLockConstants.saltBytes ||
          salt.length > 64 ||
          hash.length != AppLockConstants.hashBytes) {
        return null;
      }
      return _PinRecord(
        memory: memory,
        iterations: iterations,
        parallelism: parallelism,
        salt: salt,
        hash: hash,
      );
    } on Object {
      return null;
    }
  }
}

bool _constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}
