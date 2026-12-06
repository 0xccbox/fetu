/// Режим и интервал фонового автообновления подписок.
///
/// Значение [auto] следует интервалу провайдера (`update.interval` в JSON или
/// HTTP-заголовок `Profile-Update-Interval`). Ручные значения имеют приоритет
/// над интервалом провайдера, а [off] полностью отключает фоновое обновление.
enum SubscriptionAutoUpdateInterval {
  /// Следовать интервалу, заданному сервисом (по умолчанию).
  auto(storageName: 'auto', duration: null),

  /// Автообновление отключено (только вручную).
  off(storageName: 'off', duration: null),

  /// Раз в 30 минут.
  minutes30(storageName: '30m', duration: Duration(minutes: 30)),

  /// Раз в 1 час.
  hours1(storageName: '1h', duration: Duration(hours: 1)),

  /// Раз в 1.5 часа.
  minutes90(storageName: '90m', duration: Duration(minutes: 90)),

  /// Раз в 2 часа.
  hours2(storageName: '2h', duration: Duration(hours: 2)),

  /// Раз в 6 часов.
  hours6(storageName: '6h', duration: Duration(hours: 6)),

  /// Раз в 12 часов.
  hours12(storageName: '12h', duration: Duration(hours: 12)),

  /// Раз в 24 часа.
  hours24(storageName: '24h', duration: Duration(hours: 24));

  const SubscriptionAutoUpdateInterval({
    required this.storageName,
    required this.duration,
  });

  /// Значение для сохранения в хранилище настроек.
  final String storageName;

  /// Фиксированный интервал для ручных режимов (`null` для [auto] и [off]).
  final Duration? duration;

  /// Включено ли автообновление (всё, кроме [off]).
  bool get isEnabled => this != off;

  /// Восстанавливает значение из хранилища (неизвестное → [auto]).
  static SubscriptionAutoUpdateInterval fromStorage(String? raw) {
    for (final value in values) {
      if (value.storageName == raw) return value;
    }
    return SubscriptionAutoUpdateInterval.auto;
  }
}
