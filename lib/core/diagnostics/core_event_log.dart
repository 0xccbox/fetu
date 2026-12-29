/// Обезличенный журнал событий запуска, ядра и сетевых переходов (правило 16).
///
/// Журнал хранит только события из закрытого набора. Текст ошибок и строки
/// вывода ядра не сохраняются.
library;

import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Уровень записи в журнале диагностики.
enum CoreLogLevel {
  info,
  warn,
  error,
  fatal;

  /// Короткий префикс уровня для вывода в моноширинном журнале.
  String get tag => switch (this) {
        CoreLogLevel.info => 'INFO',
        CoreLogLevel.warn => 'WARN',
        CoreLogLevel.error => 'ERR',
        CoreLogLevel.fatal => 'FATAL',
      };
}

/// Иммутабельная обезличенная запись журнала событий.
@immutable
class CoreLogEntry {
  /// Создаёт запись журнала.
  const CoreLogEntry({
    required this.timestamp,
    required this.source,
    required this.level,
    required this.message,
  });

  /// Момент фиксации события (локальное время устройства).
  final DateTime timestamp;

  /// Источник события (`startup`, `core`, `tunnel`, `failover`, `flutter`).
  final String source;

  /// Уровень важности.
  final CoreLogLevel level;

  /// Обезличенное описание события без персональных данных.
  final String message;

  /// Форматирует запись в одну строку без IP/доменов.
  String format() {
    final local = timestamp.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '[$hh:$mm:$ss] ${level.tag}/$source: $message';
  }
}

/// Санитайзер строк ядра (`sing-box`) и исключений Dart (правило 16).
abstract final class CoreLogSanitizer {
  static final RegExp _ansiPattern = RegExp(r'\x1B\[[0-9;]*[A-Za-z]');
  static final RegExp _urlPattern = RegExp(
    r'''(?:https?|wss?|quic|h3|tls|vpn|vless|vmess|hysteria2|hy2|tuic|ss|ssr|anytls|trojan|wg|awg|socks5?)://[^\s"'<>\]\)]+''',
    caseSensitive: false,
  );
  static final RegExp _uuidPattern = RegExp(
    r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b',
  );
  static final RegExp _jsonSecretPattern = RegExp(
    r'"(password|passwd|pass|secret|token|auth|api_?key|private_?key|public_?key|short_?id|uuid|obfs-password|credential|authorization)"\s*:\s*"[^"]*"',
    caseSensitive: false,
  );
  static final RegExp _bearerPattern = RegExp(
    r'''(?:authorization\s*[:=]\s*)?(?:bearer|basic)\s+[^\s,;'"\)\]]+''',
    caseSensitive: false,
  );
  static final RegExp _secretKeyValuePattern = RegExp(
    r'''\b(password|passwd|pass|secret|token|key|uuid|private_?key|public_?key|short_?id)\b\s*[:=]\s*[^\s,;[\]"']+''',
    caseSensitive: false,
  );
  static final RegExp _emailPattern =
      RegExp(r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+');
  static final RegExp _ipv4Pattern = RegExp(
    r'\b(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?\b',
  );
  static final RegExp _ipv6BracketPattern = RegExp(
    r'\[(?:[0-9a-fA-F:]*::[0-9a-fA-F:]*|(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4})\](?::\d{1,5})?',
  );
  static final RegExp _ipv6BarePattern = RegExp(
    r'(?<![\w:])(?:(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}:){1,7}:[0-9a-fA-F:]*|::[0-9a-fA-F:]*)(?::\d{1,5})?(?![\w:])',
  );
  static final RegExp _domainPattern = RegExp(
    r'\b(?:[a-zA-Z0-9-]+\.)+(?!exe\b|srs\b|dll\b|so\b|json\b)[a-zA-Z]{2,}(?::\d{1,5})?\b',
  );
  static final RegExp _whitespace = RegExp(r'\s+');

  /// Удаляет IP-адреса, домены, URL, email, UUID и секреты из произвольной строки.
  static String sanitize(String raw, {int maxLength = 220}) {
    var clean = raw.replaceAll(_ansiPattern, ' ');
    clean = clean.replaceAll(_urlPattern, '[url]');
    clean = clean.replaceAll(_uuidPattern, '[id]');
    clean = clean.replaceAllMapped(
      _jsonSecretPattern,
      (m) => '"${m[1]}":"[redacted]"',
    );
    clean = clean.replaceAll(_bearerPattern, '[redacted]');
    clean = clean.replaceAllMapped(
      _secretKeyValuePattern,
      (m) => '${m[1]}=[redacted]',
    );
    clean = clean.replaceAll(_emailPattern, '[email]');
    clean = clean.replaceAll(_ipv6BracketPattern, '[ipv6]');
    clean = clean.replaceAll(_ipv4Pattern, '[ip]');
    clean = clean.replaceAll(_ipv6BarePattern, '[ipv6]');
    clean = clean.replaceAll(_domainPattern, '[host]');
    clean = clean.replaceAll(_whitespace, ' ').trim();
    if (clean.length > maxLength) {
      clean = '${clean.substring(0, maxLength - 1)}…';
    }
    return clean;
  }

  /// Определяет уровень важности по строке вывода ядра.
  static CoreLogLevel detectLevel(String line) {
    final lower = line.toLowerCase();
    if (lower.contains('fatal') || lower.contains('panic')) {
      return CoreLogLevel.fatal;
    }
    if (lower.contains('error')) return CoreLogLevel.error;
    if (lower.contains('warn')) return CoreLogLevel.warn;
    return CoreLogLevel.info;
  }
}

/// Кольцевой буфер последних событий запуска и работы сетевого ядра.
class CoreEventLog extends ChangeNotifier {
  /// Создаёт журнал с ограничением на [maxEntries] записей.
  CoreEventLog({this.maxEntries = 100});

  /// Глобальный экземпляр для ранних стадий старта (до инициализации DI).
  static final CoreEventLog instance = CoreEventLog();

  /// Максимум записей в памяти.
  final int maxEntries;

  final Queue<CoreLogEntry> _entries = Queue<CoreLogEntry>();
  final List<String> _startupWarnings = <String>[];

  /// Текущие записи (от старых к новым).
  List<CoreLogEntry> get entries => List.unmodifiable(_entries);

  /// Обезличенные ошибки инициализации контроллеров при запуске.
  List<String> get startupWarnings => List.unmodifiable(_startupWarnings);

  /// Закрытый список кодов сбоев подсистем, разрешённых для записи в журнал.
  ///
  /// Произвольный текст исключений, пути, домены и IP сюда попасть не могут:
  /// метод [recordSubsystemIssue] игнорирует всё, чего нет в этом наборе.
  static const Set<String> subsystemIssueCodes = <String>{
    'storage_open_failed',
    'device_id_read_failed',
    'device_id_write_failed',
    'tv_check_failed',
    'settings_save_failed',
    'settings_rollback_failed',
    'providers_clear_failed',
    'app_reset_autostart_failed',
    'app_reset_failed',
    'app_reset_disconnect_failed',
    'app_reset_kill_switch_failed',
    'app_reset_providers_failed',
    'app_reset_ruleset_cache_failed',
    'app_reset_storage_failed',
    'app_reset_split_tunnel_failed',
    'app_reset_roaming_failed',
    'app_reset_servers_failed',
    'app_reset_settings_failed',
    'app_reset_marker_failed',
    'app_reset_resume_failed',
    'network_memory_save_failed',
    'session_memory_save_failed',
    'session_memory_load_failed',
    'subscription_read_timeout',
    'subscription_read_failed',
    'update_dismiss_save_failed',
  };

  /// Минимальный интервал между одинаковыми кодами сбоев подсистем (антифлуд).
  static const Duration subsystemIssueDedupWindow = Duration(minutes: 1);

  final Map<String, DateTime> _lastSubsystemIssueAt = <String, DateTime>{};

  /// Записывает сбой подсистемы по строго фиксированному коду из белого списка.
  ///
  /// Повтор того же кода чаще, чем раз в [subsystemIssueDedupWindow], схлопывается:
  /// фоновая ошибка записи на заполненный диск не вытеснит события туннеля из буфера.
  void recordSubsystemIssue(
    String code, {
    CoreLogLevel level = CoreLogLevel.error,
    DateTime? at,
  }) {
    if (!subsystemIssueCodes.contains(code)) return;
    final now = at ?? DateTime.now();
    final last = _lastSubsystemIssueAt[code];
    if (last != null && now.difference(last) < subsystemIssueDedupWindow) {
      return;
    }
    _lastSubsystemIssueAt[code] = now;
    _appendEntry('subsystem', level, code, now);
  }

  /// Фиксирует сбой инициализации известного компонента.
  void recordInitFailure(String component, Object error) {
    const knownComponents = {
      'appVersion',
      'nodeProtocolPreferences',
      'themeController',
      'settingsController',
      'networkMemory',
      'splitTunnelController',
      'tunnelSessionMigration',
      'networkRoaming',
      'lastServerMemory',
    };
    if (knownComponents.contains(component) &&
        !_startupWarnings.contains(component)) {
      _startupWarnings.add(component);
    }
    record('startup', CoreLogLevel.error, 'init_failed');
  }

  /// Сохраняет событие без произвольного текста источника или сообщения.
  void record(
    String source,
    CoreLogLevel level,
    String rawMessage, {
    DateTime? at,
  }) {
    final message = switch (source) {
      'flutter' => 'framework_error',
      'platform' => 'platform_error',
      'zone' => 'unhandled_error',
      'startup' =>
        level == CoreLogLevel.fatal ? 'bootstrap_failed' : 'init_failed',
      'core' => coreEvent(level),
      'tunnel' => switch (rawMessage) {
          'state=connected' => 'tunnel_connected',
          'state=disconnected' => 'tunnel_disconnected',
          'state=error' => 'tunnel_error',
          _ => 'tunnel_event',
        },
      'failover' =>
        level == CoreLogLevel.error ? 'channels_exhausted' : 'channel_switched',
      'strict_isolation' => rawMessage.startsWith('exit_pinned ')
          ? 'exit_pinned'
          : rawMessage.startsWith('exit_confirmed ')
              ? 'exit_confirmed'
              : 'exit_changed',
      'auto_connect' => level == CoreLogLevel.info
          ? 'auto_connect_started'
          : 'auto_connect_skipped',
      _ => null,
    };
    if (message == null) return;
    _appendEntry(source, level, message, at);
  }

  void _appendEntry(
    String source,
    CoreLogLevel level,
    String message,
    DateTime? at,
  ) {
    _entries.addLast(
      CoreLogEntry(
        timestamp: at ?? DateTime.now(),
        source: source,
        level: level,
        message: message,
      ),
    );
    while (_entries.length > maxEntries) {
      _entries.removeFirst();
    }
    _notifySafe();
  }

  /// Фиксирует предупреждение/ошибку нативного ядра (`core_warn:...` или строку stderr).
  void recordCoreLine(String rawLine) {
    if (rawLine.trim().isEmpty) return;
    final level = coreLineLevel(rawLine);
    record('core', level, coreEvent(level));
  }

  /// Определяет важность события по нативной строке.
  static CoreLogLevel coreLineLevel(String rawLine) =>
      rawLine.startsWith('core_warn:')
          ? CoreLogLevel.warn
          : CoreLogSanitizer.detectLevel(rawLine);

  /// Фиксированное событие из журнала ядра.
  static String coreEvent(CoreLogLevel level) => switch (level) {
        CoreLogLevel.info => 'core_event',
        CoreLogLevel.warn => 'core_warning',
        CoreLogLevel.error => 'core_error',
        CoreLogLevel.fatal => 'core_fatal',
      };

  /// Очищает журнал событий в памяти (ошибки старта сохраняются для отчёта).
  void clear() {
    _lastSubsystemIssueAt.clear();
    if (_entries.isEmpty) return;
    _entries.clear();
    _notifySafe();
  }

  /// Полностью сбрасывает и записи, и предупреждения старта (для тестов/перезапуска).
  void resetAll() {
    _entries.clear();
    _startupWarnings.clear();
    _lastSubsystemIssueAt.clear();
    _notifySafe();
  }

  void _notifySafe() {
    // Отложенный notify, если ошибка/событие зафиксировано прямо во время build/layout (FlutterError.onError).
    try {
      final phase = SchedulerBinding.instance.schedulerPhase;
      if (phase == SchedulerPhase.persistentCallbacks ||
          phase == SchedulerPhase.midFrameMicrotasks) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (hasListeners) notifyListeners();
        });
        return;
      }
    } catch (_) {
      // В чистых Dart unit-тестах SchedulerBinding может быть не инициализирован.
    }
    notifyListeners();
  }
}
