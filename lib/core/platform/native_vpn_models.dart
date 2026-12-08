/// Модели данных нативного VPN-канала: статус, метрики, ошибка.
///
/// Вынесены из [VpnMethodChannel]-канала, чтобы оба слоя (канал и
/// потребители метрик) жили в маленьких файлах; канал ре-экспортирует
/// модели, поэтому импорты не меняются.
library;

/// Исключение платформенного канала VPN.
class VpnChannelException implements Exception {
  final String message;
  final String? code;
  final dynamic details;

  const VpnChannelException(this.message, {this.code, this.details});

  @override
  String toString() => 'VpnChannelException: $message (code: $code)';
}

/// Статус VPN-подключения из нативного слоя.
enum NativeVpnStatus {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error;

  factory NativeVpnStatus.fromString(String value) {
    return switch (value) {
      'disconnected' => NativeVpnStatus.disconnected,
      'connecting' => NativeVpnStatus.connecting,
      'connected' => NativeVpnStatus.connected,
      'disconnecting' => NativeVpnStatus.disconnecting,
      'error' => NativeVpnStatus.error,
      _ => NativeVpnStatus.disconnected,
    };
  }
}

/// Метрики VPN-подключения из нативного слоя.
class NativeVpnMetrics {
  final int uploadBytes;
  final int downloadBytes;
  final int uploadSpeed; // bytes/sec
  final int downloadSpeed; // bytes/sec
  final int ping; // ms
  final int? durationSeconds;
  final DateTime timestamp;

  const NativeVpnMetrics({
    required this.uploadBytes,
    required this.downloadBytes,
    required this.uploadSpeed,
    required this.downloadSpeed,
    required this.ping,
    this.durationSeconds,
    required this.timestamp,
  });

  factory NativeVpnMetrics.fromMap(Map<dynamic, dynamic> map) {
    return NativeVpnMetrics(
      uploadBytes: (map['uploadBytes'] as num?)?.toInt() ?? 0,
      downloadBytes: (map['downloadBytes'] as num?)?.toInt() ?? 0,
      uploadSpeed: (map['uploadSpeed'] as num?)?.toInt() ?? 0,
      downloadSpeed: (map['downloadSpeed'] as num?)?.toInt() ?? 0,
      ping: (map['ping'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt(),
      timestamp: DateTime.now(),
    );
  }
}
