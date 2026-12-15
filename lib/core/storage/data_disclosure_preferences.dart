import '../diagnostics/core_event_log.dart';
import 'key_value_storage.dart';

/// Действия, для которых пользователь подтверждает пояснение в приложении.
enum DataDisclosure {
  /// Отправка запроса за подпиской.
  subscription('subscription_data_disclosure', '1'),

  /// Первое подключение к VPN на Android.
  vpn('android_vpn_disclosure', '1');

  const DataDisclosure(this._key, this._revision);

  final String _key;
  final String _revision;
}

/// Хранит подтверждения отдельно от подписок и разрешений Android.
final class DataDisclosurePreferences {
  /// Создаёт хранилище поверх обычных локальных настроек приложения.
  DataDisclosurePreferences(this._storage);

  final KeyValueStorage _storage;
  final Set<DataDisclosure> _accepted = {};

  /// Восстанавливает только подтверждения актуальных редакций пояснений.
  Future<void> initialize() async {
    for (final disclosure in DataDisclosure.values) {
      try {
        if (await _storage.read(key: disclosure._key) == disclosure._revision) {
          _accepted.add(disclosure);
        }
      } on Object catch (error) {
        CoreEventLog.instance.recordInitFailure('dataDisclosure', error);
      }
    }
  }

  /// Возвращает, подтвердил ли пользователь текущее пояснение.
  bool isAccepted(DataDisclosure disclosure) => _accepted.contains(disclosure);

  /// Сохраняет подтверждение после явного действия пользователя.
  Future<void> accept(DataDisclosure disclosure) async {
    if (!_accepted.add(disclosure)) return;
    try {
      await _storage.write(key: disclosure._key, value: disclosure._revision);
    } on Object catch (error) {
      // При сбое записи подтверждение действует только в открытом приложении.
      CoreEventLog.instance.record(
        'data_disclosure',
        CoreLogLevel.warn,
        'preferences write failed (${error.runtimeType})',
      );
    }
  }

  /// Сбрасывает сохранённые подтверждения в памяти (при полном сбросе).
  void reset() => _accepted.clear();
}
