/// Контроллер панели диагностики в настройках (ChangeNotifier).
///
/// Управляет измерением Real-Delay, журналом обезличенных событий ядра и сборкой
/// диагностического отчёта; зонд выполняется только по кнопке пользователя
/// (AGENTS.md, правило 23: никакого фонового поллинга).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/diagnostics/core_event_log.dart';
import '../models/diagnostic_report.dart';
import '../services/diagnostic_report_builder.dart';
import '../services/real_delay_probe.dart';

/// Провайдер обезличенных строк вывода нативного ядра `sing-box`.
typedef NativeCoreLogsProvider = Future<List<String>> Function();

/// Контроллер диагностики для UI.
class DiagnosticsController extends ChangeNotifier {
  /// Создаёт контроллер.
  ///
  /// [builder] — сборщик отчёта; [probe] — зонд Real-Delay;
  /// [isTunnelActive] — провайдер активности туннеля (зонд имеет
  /// смысл только при подключённом VPN).
  DiagnosticsController({
    required DiagnosticReportBuilder builder,
    required RealDelayProbe probe,
    required bool Function() isTunnelActive,
    CoreEventLog? eventLog,
    NativeCoreLogsProvider? nativeCoreLogsProvider,
    List<Listenable> snapshotDependencies = const <Listenable>[],
  })  : _builder = builder,
        _probe = probe,
        _isTunnelActive = isTunnelActive,
        _eventLog = eventLog,
        _nativeCoreLogsProvider = nativeCoreLogsProvider,
        _snapshotDependencies = List<Listenable>.unmodifiable(
          snapshotDependencies,
        ) {
    _eventLog?.addListener(_onEventLogChanged);
  }

  final DiagnosticReportBuilder _builder;
  final RealDelayProbe _probe;
  final bool Function() _isTunnelActive;
  final CoreEventLog? _eventLog;
  final NativeCoreLogsProvider? _nativeCoreLogsProvider;
  final List<Listenable> _snapshotDependencies;
  bool _dependenciesAttached = false;

  DiagnosticReport? _report;
  bool _reportStale = false;
  int? _realDelayMs;
  bool _isProbing = false;
  bool _lastProbeFailed = false;
  bool _isLoadingLogs = false;
  bool _disposed = false;
  List<String> _nativeCoreLogs = const <String>[];

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  /// Последний собранный отчёт (null — ещё не собирали).
  ///
  /// Отчёт собирается лениво: пока панель диагностики закрыта, тики метрик
  /// подключения только помечают его устаревшим.
  DiagnosticReport? get report {
    if ((_reportStale || _report == null) && !_disposed) _buildReport();
    return _report;
  }

  /// Последний результат зонда Real-Delay (null — не измерялся).
  int? get realDelayMs => _realDelayMs;

  /// Выполняется ли зонд прямо сейчас.
  bool get isProbing => _isProbing;

  /// Активен ли VPN-туннель прямо сейчас.
  bool get isTunnelActive => _isTunnelActive();

  /// Неудачной ли была последняя попытка проверки задержки.
  bool get lastProbeFailed => _lastProbeFailed;

  /// Идёт ли загрузка лога ядра из нативного канала.
  bool get isLoadingLogs => _isLoadingLogs;

  /// Записи обезличенного журнала запуска, туннеля и failover.
  List<CoreLogEntry> get eventEntries =>
      _eventLog?.entries ?? const <CoreLogEntry>[];

  /// Обезличенные ошибки инициализации контроллеров при запуске.
  List<String> get startupWarnings =>
      _eventLog?.startupWarnings ?? const <String>[];

  /// Последние обезличенные строки нативного ядра `sing-box`.
  List<String> get nativeCoreLogs => _nativeCoreLogs;

  /// Объединённый список последних строк для отображения и копирования.
  List<String> get formattedLogLines => [
        for (final entry in eventEntries) entry.format(),
        for (final line in _nativeCoreLogs) '[native] $line',
      ];

  void _onEventLogChanged() => _rebuildSnapshotOnly();

  /// Подключает зависимости снимка только пока отчёт кому-то нужен.
  ///
  /// Пока панель диагностики закрыта, контроллер не слушает тики метрик
  /// подключения (1 Гц) и другие контроллеры — они не будят лишнюю работу.
  void _attachDependencies() {
    if (_dependenciesAttached || _disposed) return;
    _dependenciesAttached = true;
    for (final dep in _snapshotDependencies) {
      dep.addListener(_rebuildSnapshotOnly);
    }
  }

  void _detachDependencies() {
    if (!_dependenciesAttached) return;
    _dependenciesAttached = false;
    for (final dep in _snapshotDependencies) {
      dep.removeListener(_rebuildSnapshotOnly);
    }
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _attachDependencies();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!_disposed && !hasListeners) _detachDependencies();
  }

  void _buildReport() {
    _attachDependencies();
    if (!_isTunnelActive()) _resetInactiveProbe();
    _report = _builder.build(realDelayMs: _realDelayMs);
    _reportStale = false;
  }

  /// Замер Real-Delay относится к текущему туннелю: после отключения старый
  /// результат нельзя показывать как состояние проверки.
  void _resetInactiveProbe() {
    _realDelayMs = null;
    _lastProbeFailed = false;
  }

  void _rebuildSnapshotOnly() {
    if (_disposed) return;
    // Без слушателей (панель диагностики закрыта) не собираем отчёт на каждый
    // тик метрик подключения (1 Гц): помечаем устаревшим и соберём при чтении.
    if (!hasListeners) {
      if (!_isTunnelActive()) _resetInactiveProbe();
      _reportStale = true;
      return;
    }
    _buildReport();
    _safeNotify();
  }

  /// Пересобирает отчёт с текущим состоянием и обновляет нативный лог ядра.
  void refresh() {
    if (_disposed) return;
    _rebuildSnapshotOnly();
    if (_nativeCoreLogsProvider != null) {
      unawaited(refreshCoreLogs());
    }
  }

  /// Загружает последние обезличенные события нативного ядра `sing-box`.
  Future<void> refreshCoreLogs() async {
    final provider = _nativeCoreLogsProvider;
    if (_disposed || provider == null || _isLoadingLogs) return;
    _isLoadingLogs = true;
    _safeNotify();
    try {
      final raw = await provider();
      if (_disposed) return;
      _nativeCoreLogs = List.unmodifiable(
        raw
            .where((line) => line.trim().isNotEmpty)
            .map(CoreEventLog.coreLineLevel)
            .map(CoreEventLog.coreEvent),
      );
    } on Object {
      // Отсутствие логов ядра не должно ломать панель диагностики.
    } finally {
      _isLoadingLogs = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _eventLog?.removeListener(_onEventLogChanged);
    _detachDependencies();
    super.dispose();
  }

  /// Запускает зонд Real-Delay (только при активном туннеле).
  ///
  /// Returns: true — зонд выполнен (результат или сбой в
  /// [realDelayMs]); false — туннель не активен, зонд пропущен.
  Future<bool> measureRealDelay() async {
    if (_disposed) return false;
    if (!_isTunnelActive()) {
      _realDelayMs = null;
      _lastProbeFailed = false;
      _safeNotify();
      return false;
    }

    _isProbing = true;
    _lastProbeFailed = false;
    _safeNotify();

    try {
      final delay = await _probe.probe();
      if (_disposed) return false;
      _realDelayMs = delay?.inMilliseconds;
      _lastProbeFailed = delay == null;
      return true;
    } finally {
      _isProbing = false;
      refresh();
    }
  }
}
