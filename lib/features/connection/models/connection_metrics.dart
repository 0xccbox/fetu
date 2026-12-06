/// Метрики текущего VPN-подключения.
///
/// Содержит информацию о скорости, трафике и времени подключения.
class ConnectionMetrics {
  /// Скорость загрузки (bytes/sec)
  final int downloadSpeed;

  /// Скорость выгрузки (bytes/sec)
  final int uploadSpeed;

  /// Загружено всего (bytes)
  final int totalDownloaded;

  /// Выгружено всего (bytes)
  final int totalUploaded;

  /// Длительность подключения (секунды)
  final int connectionDuration;

  /// Задержка (ping) в миллисекундах
  final int? latency;

  const ConnectionMetrics({
    this.downloadSpeed = 0,
    this.uploadSpeed = 0,
    this.totalDownloaded = 0,
    this.totalUploaded = 0,
    this.connectionDuration = 0,
    this.latency,
  });

  /// Создать пустые метрики (для отключенного состояния)
  const ConnectionMetrics.empty()
      : downloadSpeed = 0,
        uploadSpeed = 0,
        totalDownloaded = 0,
        totalUploaded = 0,
        connectionDuration = 0,
        latency = null;

  /// Создать копию с изменёнными полями
  ConnectionMetrics copyWith({
    int? downloadSpeed,
    int? uploadSpeed,
    int? totalDownloaded,
    int? totalUploaded,
    int? connectionDuration,
    int? latency,
  }) {
    return ConnectionMetrics(
      downloadSpeed: downloadSpeed ?? this.downloadSpeed,
      uploadSpeed: uploadSpeed ?? this.uploadSpeed,
      totalDownloaded: totalDownloaded ?? this.totalDownloaded,
      totalUploaded: totalUploaded ?? this.totalUploaded,
      connectionDuration: connectionDuration ?? this.connectionDuration,
      latency: latency ?? this.latency,
    );
  }

  /// Форматировать скорость в человекочитаемый вид (KB/s, MB/s)
  static String formatSpeed(int bytesPerSecond) {
    final safe = bytesPerSecond < 0 ? 0 : bytesPerSecond;
    if (safe < 1024 * 1024) {
      return '${(safe / 1024).toStringAsFixed(1)} KB/s';
    } else {
      return '${(safe / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
  }

  /// Форматировать трафик в человекочитаемый вид (KB, MB, GB)
  static String formatBytes(int bytes) {
    final safe = bytes < 0 ? 0 : bytes;
    if (safe < 1024) {
      return '$safe B';
    } else if (safe < 1024 * 1024) {
      return '${(safe / 1024).toStringAsFixed(1)} KB';
    } else if (safe < 1024 * 1024 * 1024) {
      return '${(safe / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(safe / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
  }

  /// Форматировать суммарный трафик сессии: в мегабайтах, гигабайтах и терабайтах.
  static String formatTrafficMbGb(int bytes) {
    final safe = bytes < 0 ? 0 : bytes;
    const bytesPerMb = 1024 * 1024;
    const bytesPerGb = 1024 * 1024 * 1024;
    const bytesPerTb = 1024 * bytesPerGb;
    if (safe < bytesPerGb) {
      return '${(safe / bytesPerMb).toStringAsFixed(1)} MB';
    }
    if (safe >= bytesPerTb) {
      return '${(safe / bytesPerTb).toStringAsFixed(2)} TB';
    }
    final gb = safe / bytesPerGb;
    return gb >= 100
        ? '${gb.toStringAsFixed(1)} GB'
        : '${gb.toStringAsFixed(2)} GB';
  }

  /// Форматировать длительность, показывая часы при ненулевом значении
  /// или когда [alwaysShowHours] задан для таймера подключения.
  static String formatDuration(int seconds, {bool alwaysShowHours = false}) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0 || alwaysShowHours) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${secs.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:'
          '${secs.toString().padLeft(2, '0')}';
    }
  }

  /// Форматирует длительность компактно: mm:ss до 1 часа, H:mm:ss после.
  ///
  /// Не показывает лишние 00: до наступления часа (например, 00:19 вместо 00:00:19),
  /// а для долгих сессий показывает часы без ограничений (1:05:30, 24:12:00).
  static String formatDurationCompact(int seconds) {
    if (seconds <= 0) return '00:00';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    final m = minutes.toString().padLeft(2, '0');
    final s = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$m:$s';
    }
    return '$m:$s';
  }

  @override
  String toString() {
    return 'ConnectionMetrics('
        'down: ${formatSpeed(downloadSpeed)}, '
        'up: ${formatSpeed(uploadSpeed)}, '
        'total: ${formatBytes(totalDownloaded + totalUploaded)}, '
        'duration: ${formatDuration(connectionDuration)}, '
        'latency: ${latency ?? "—"}ms'
        ')';
  }
}
