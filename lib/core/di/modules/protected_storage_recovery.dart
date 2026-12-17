import 'package:fetu/core/network/device_identity.dart';
import 'package:fetu/core/storage/serialized_secure_storage.dart';
import 'package:fetu/features/connection/services/tunnel_session_memory.dart';
import 'package:fetu/features/subscription/controllers/providers_controller.dart';

/// Восстанавливает приложение после недоступности защищённого хранилища.
///
/// Стирает повреждённые секреты, записи провайдеров, HWID и сохранённую
/// сессию туннеля; настройки и правила в Hive остаются на месте.
class ProtectedStorageRecovery {
  const ProtectedStorageRecovery({
    required SerializedSecureStorage secureStorage,
    required ProvidersController providers,
    DeviceIdentity? deviceIdentity,
    TunnelSessionMemory? sessionMemory,
  })  : _secureStorage = secureStorage,
        _providers = providers,
        _deviceIdentity = deviceIdentity,
        _sessionMemory = sessionMemory;

  final SerializedSecureStorage _secureStorage;
  final ProvidersController _providers;
  final DeviceIdentity? _deviceIdentity;
  final TunnelSessionMemory? _sessionMemory;

  /// Возвращает false, если защищённое хранилище стереть не удалось.
  Future<bool> reset() async {
    try {
      await _secureStorage.deleteAll();
    } on Object {
      return false;
    }
    try {
      await _providers.clearStoredProviders();
    } on Object {
      // Секреты уже стёрты; очистка памяти — лучшее усилие.
    }
    try {
      await _deviceIdentity?.clearStored();
    } on Object {
      // Лучшее усилие: новый HWID создастся при следующем запросе.
    }
    try {
      await _sessionMemory?.clear();
    } on Object {
      // Лучшее усилие: сессия перезапишется при следующем подключении.
    }
    return true;
  }
}
