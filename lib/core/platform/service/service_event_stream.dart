/// SSE-клиент и трекер снимков состояния системной службы Fetu.
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../constants/service_constants.dart';
import '../../constants/windows_core_constants.dart';
import '../vpn_method_channel.dart';
import 'service_endpoint.dart';

/// Вычисляет скорость, дедуплицирует ошибки ядра и интерпретирует снимки.
final class ServiceSnapshotTracker {
  NativeVpnMetrics? _lastMetrics;
  int? _lastDown;
  int? _lastUp;
  DateTime? _lastAt;
  int _lastCoreErrorSeq = 0;

  /// Последняя опубликованная метрика (или `null` после сброса).
  NativeVpnMetrics? get lastMetrics => _lastMetrics;

  /// Полностью сбрасывает счётчики трафика и последовательность ошибок ядра.
  void resetAll() {
    _lastCoreErrorSeq = 0;
    resetMetrics();
  }

  /// Сбрасывает накопленные счётчики при остановке/паузе мониторинга.
  void resetMetrics({bool clearLast = true}) {
    _lastDown = null;
    _lastUp = null;
    _lastAt = null;
    if (clearLast) _lastMetrics = null;
  }

  /// Обрабатывает JSON-снимок от службы и вызывает колбэки для изменившегося состояния.
  void processSnapshot(
    Map<String, dynamic> reply, {
    required NativeVpnStatus currentStatus,
    required void Function(bool supported) onKillSwitchSupported,
    required void Function(NativeVpnStatus next) onStatus,
    required void Function(String message) onError,
    required void Function(NativeVpnMetrics metrics) onMetrics,
    required void Function() onTerminalState,
  }) {
    final ksRaw = reply['killSwitchSupported'];
    if (ksRaw is bool) onKillSwitchSupported(ksRaw);

    final status = NativeVpnStatus.fromString(reply['status'] as String? ?? '');
    if (status == NativeVpnStatus.disconnected &&
        currentStatus != NativeVpnStatus.disconnected) {
      onTerminalState();
      onStatus(NativeVpnStatus.disconnected);
      return;
    }

    final coreSeq = (reply['coreErrorSeq'] as num?)?.toInt() ?? 0;
    final coreError = reply['coreError'] as String?;
    if (coreSeq > _lastCoreErrorSeq) {
      _lastCoreErrorSeq = coreSeq;
      if (coreError != null && coreError.isNotEmpty) {
        onError(coreError);
      }
    }

    if (status == NativeVpnStatus.error &&
        currentStatus != NativeVpnStatus.error) {
      onTerminalState();
      final ksActive = reply['killSwitchActive'] == true ||
          reply['error'] == 'kill_switch_active';
      onError(
        ksActive
            ? 'kill_switch_active'
            : (reply['error'] as String? ?? 'core exited'),
      );
      onStatus(NativeVpnStatus.error);
      return;
    }

    onMetrics(recordMetrics(reply));
  }

  /// Преобразует снимок службы с накопительными байтами в [NativeVpnMetrics].
  NativeVpnMetrics recordMetrics(Map<String, dynamic> reply) {
    final down = (reply['downloadBytes'] as num?)?.toInt() ?? 0;
    final up = (reply['uploadBytes'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    var downSpeed = 0;
    var upSpeed = 0;
    final previousDown = _lastDown;
    final previousUp = _lastUp;
    final previousAt = _lastAt;
    if (previousDown != null && previousUp != null && previousAt != null) {
      final seconds =
          (now.difference(previousAt).inMilliseconds.clamp(1, 1 << 30)) / 1000;
      downSpeed = ((down - previousDown) / seconds).round().clamp(0, 1 << 40);
      upSpeed = ((up - previousUp) / seconds).round().clamp(0, 1 << 40);
    }
    _lastDown = down;
    _lastUp = up;
    _lastAt = now;
    final metrics = NativeVpnMetrics(
      uploadBytes: up,
      downloadBytes: down,
      uploadSpeed: upSpeed,
      downloadSpeed: downSpeed,
      ping: 0,
      durationSeconds: (reply['durationSeconds'] as num?)?.toInt(),
      timestamp: now,
    );
    _lastMetrics = metrics;
    return metrics;
  }
}

/// Читает поток мгновенных снимков состояния от системной службы через SSE
/// (`GET /v1/events`), с автоматическим переходом на опрос `GET /v1/state`
/// при ответе 404/405/501 (старая служба или тестовый адаптер).
final class ServiceEventStream {
  /// Создаёт монитор состояния службы.
  ServiceEventStream({
    required Dio dio,
    required ServiceEndpoint? Function() readEndpoint,
    required Future<Map<String, dynamic>?> Function() fetchState,
    required bool Function() shouldSkipSnapshot,
    required void Function(Map<String, dynamic> snapshot) onSnapshot,
    Duration reconnectDelay = ServiceConstants.eventReconnectDelay,
  })  : _dio = dio,
        _readEndpoint = readEndpoint,
        _fetchState = fetchState,
        _shouldSkipSnapshot = shouldSkipSnapshot,
        _onSnapshot = onSnapshot,
        _reconnectDelay = reconnectDelay;

  final Dio _dio;
  final ServiceEndpoint? Function() _readEndpoint;
  final Future<Map<String, dynamic>?> Function() _fetchState;
  final bool Function() _shouldSkipSnapshot;
  final void Function(Map<String, dynamic> snapshot) _onSnapshot;
  final Duration _reconnectDelay;

  bool _running = false;
  bool _pollingFallback = false;
  bool _pollingInFlight = false;
  CancelToken? _cancelToken;
  Timer? _reconnectTimer;
  Completer<bool>? _reconnectCompleter;
  Timer? _pollTimer;

  /// Активен ли мониторинг.
  bool get isRunning => _running;

  /// Запускает SSE-поток либо резервный опрос.
  void start() {
    if (_running) return;
    _running = true;
    if (_pollingFallback) {
      _startFallbackPoller();
      return;
    }
    // Запускаем новый цикл даже если предыдущий ещё выходит из `stop()`.
    // `stop()` уже разбудил его ожидание переподключения, поэтому старый
    // цикл завершится, не сделав запроса; новый сразу ждёт свой результат.
    unawaited(_runLoop());
  }

  /// Останавливает поток, таймеры и отменяет активное соединение.
  void stop() {
    _running = false;
    _completeReconnect(false);
    _pollTimer?.cancel();
    _pollTimer = null;
    _cancelToken?.cancel();
    _cancelToken = null;
  }

  Future<void> _runLoop() async {
    while (_running && !_pollingFallback) {
      final endpoint = _readEndpoint();
      if (endpoint == null) {
        _running = false;
        return;
      }
      try {
        await _consumeOnce(endpoint);
      } on Object {
        // Любая ошибка (включая ошибки декодирования потока) не должна
        // крутить цикл без паузы: ниже ждём задержку переподключения.
      }
      if (!_running || _pollingFallback) return;
      final shouldRetry = await _waitReconnect();
      if (!shouldRetry) return;
    }
  }

  Future<void> _consumeOnce(ServiceEndpoint endpoint) async {
    final token = CancelToken();
    _cancelToken = token;
    try {
      final response = await _dio.request<Object?>(
        'http://${WindowsCoreConstants.clashHost}:${endpoint.port}'
        '${ServiceConstants.eventsPath}',
        cancelToken: token,
        options: Options(
          method: 'GET',
          followRedirects: false,
          headers: {
            'Authorization': 'Bearer ${endpoint.token}',
            'Accept': 'text/event-stream',
          },
          sendTimeout: ServiceConstants.eventConnectTimeout,
          receiveTimeout: Duration.zero,
          responseType: ResponseType.stream,
          validateStatus: (_) => true,
        ),
      );

      final status = response.statusCode ?? 0;
      final contentType =
          (response.headers.value(Headers.contentTypeHeader) ?? '')
              .toLowerCase();
      final isSse = contentType.contains('text/event-stream');
      if (status == 404 ||
          status == 405 ||
          status == 501 ||
          (status >= 200 && status < 300 && !isSse)) {
        _enableFallback();
        return;
      }
      final data = response.data;
      if (status < 200 || status >= 300 || data is! ResponseBody) return;

      final dataLines = <String>[];
      await for (final line
          in utf8.decoder.bind(data.stream).transform(const LineSplitter())) {
        if (!_running) return;
        if (line.isEmpty) {
          _dispatchBuffered(dataLines);
          continue;
        }
        if (line.startsWith(':')) continue;
        if (line.startsWith('data:')) {
          var value = line.substring(5);
          if (value.startsWith(' ')) value = value.substring(1);
          dataLines.add(value);
        }
      }
      _dispatchBuffered(dataLines);
    } on DioException {
      // Переподключимся через таймер, если мониторинг ещё активен.
    } finally {
      if (identical(_cancelToken, token)) {
        _cancelToken = null;
      }
    }
  }

  void _enableFallback() {
    _pollingFallback = true;
    if (_running) _startFallbackPoller();
  }

  void _startFallbackPoller() {
    if (_pollTimer != null || !_running) return;
    _pollTimer = Timer.periodic(
      ServiceConstants.pollInterval,
      (_) => unawaited(_pollOnce()),
    );
  }

  Future<void> _pollOnce() async {
    if (!_running || _pollingInFlight || _shouldSkipSnapshot()) return;
    _pollingInFlight = true;
    try {
      final reply = await _fetchState();
      if (_running && reply != null && !_shouldSkipSnapshot()) {
        _onSnapshot(reply);
      }
    } finally {
      _pollingInFlight = false;
    }
  }

  void _dispatchBuffered(List<String> dataLines) {
    if (dataLines.isEmpty) return;
    final payload = dataLines.join('\n');
    dataLines.clear();
    if (_shouldSkipSnapshot()) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        _onSnapshot(decoded);
      }
    } on FormatException {
      // Игнорируем повреждённый кадр SSE без разрыва потока.
    }
  }

  Future<bool> _waitReconnect() {
    if (!_running || _pollingFallback) return Future<bool>.value(false);
    final completer = Completer<bool>();
    _completeReconnect(false);
    _reconnectCompleter = completer;
    _reconnectTimer = Timer(_reconnectDelay, () {
      _reconnectTimer = null;
      if (identical(_reconnectCompleter, completer)) {
        _reconnectCompleter = null;
      }
      if (!completer.isCompleted) {
        completer.complete(_running && !_pollingFallback);
      }
    });
    return completer.future;
  }

  void _completeReconnect(bool value) {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final completer = _reconnectCompleter;
    _reconnectCompleter = null;
    if (completer != null && !completer.isCompleted) {
      completer.complete(value);
    }
  }
}
