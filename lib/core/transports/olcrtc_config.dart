/// Схема и генератор YAML-конфигурации внешнего модуля OlcRTC.
///
/// Модуль запускается отдельным процессом и слушает локальный SOCKS5;
/// провайдер не управляет listen-полями, ключом комнаты и транспортом вне
/// разрешённого allowlist. Здесь только чистая валидация и сборка YAML.
library;

import 'transport_module_runtime.dart';

/// Нормализация и проверка параметров OlcRTC.
abstract final class OlcRtcConfig {
  const OlcRtcConfig._();

  /// Поддерживаемые сервисы-провайдеры (Ghostlane fork).
  static const Set<String> providers = {
    'jitsi',
    'telemost',
    'wbstream',
    'salutejazz',
    'vkcalls',
    'mtslink',
    'dion',
    'ktalk',
    'bitrix24',
    'vkteams',
    'max',
    'none',
  };

  /// Поддерживаемые транспорты.
  static const Set<String> transports = {
    'datachannel',
    'vp8channel',
    'seichannel',
    'videochannel',
  };

  /// Разрешённые поля конфига модуля (allowlist).
  static const Set<String> allowedFields = {
    'provider',
    'transport',
    'room_id',
    'channel_id',
    'key',
    'dns_server',
    'dns_servers',
    'udp',
    'vp8_fps',
    'vp8_batch_size',
    'sei_fps',
    'sei_batch_size',
    'sei_fragment_size',
    'sei_ack_timeout_ms',
    'video_width',
    'video_height',
    'video_fps',
    'video_codec',
    'video_qr_size',
    'video_qr_recovery',
    'video_tile_module',
    'video_tile_rs',
    'direct_rules',
    'liveness_interval',
    'liveness_timeout',
    'liveness_failures',
    'max_session_duration',
    'debug',
    'engine_name',
    'engine_url',
    'engine_token',
    'token',
  };

  /// Секретные поля, которые нельзя писать в логи/диагностику.
  static const Set<String> redactFields = {
    'key',
    'room_id',
    'token',
    'engine_token',
    'engine_url',
  };

  static const Map<String, String> _aliases = {
    'auth_provider': 'provider',
    'net_transport': 'transport',
    'room': 'room_id',
    'room_url': 'room_id',
    'room_channel': 'channel_id',
    'channel': 'channel_id',
    'crypto_key': 'key',
    'encryption_key': 'key',
    'key_hex': 'key',
    'dns': 'dns_server',
    'vp8-fps': 'vp8_fps',
    'vp8Fps': 'vp8_fps',
    'vp8-batch': 'vp8_batch_size',
    'vp8-batch-size': 'vp8_batch_size',
    'vp8BatchSize': 'vp8_batch_size',
    'sei-fps': 'sei_fps',
    'seiFps': 'sei_fps',
    'sei-batch': 'sei_batch_size',
    'sei-batch-size': 'sei_batch_size',
    'sei-batchSize': 'sei_batch_size',
    'sei-frag': 'sei_fragment_size',
    'sei-fragment-size': 'sei_fragment_size',
    'sei-ack-ms': 'sei_ack_timeout_ms',
    'sei-ack-timeout-ms': 'sei_ack_timeout_ms',
    'video-w': 'video_width',
    'video-width': 'video_width',
    'videoWidth': 'video_width',
    'video-h': 'video_height',
    'video-height': 'video_height',
    'videoHeight': 'video_height',
    'video-fps': 'video_fps',
    'videoFps': 'video_fps',
    'video-codec': 'video_codec',
    'videoCodec': 'video_codec',
    'video-qr-size': 'video_qr_size',
    'video-qr-recovery': 'video_qr_recovery',
    'video-tile-module': 'video_tile_module',
    'video-tile-rs': 'video_tile_rs',
    'route_direct': 'direct_rules',
    'direct': 'direct_rules',
    'engine': 'engine_name',
    'auth_token': 'token',
  };

  static const Set<String> _transportAliases = {
    'fps',
    'batch',
    'frag',
    'ack-ms',
    'ack_ms',
  };

  /// Разрешено ли сырое поле конфига (каноническое имя или алиас).
  static bool isAllowedField(String key) =>
      allowedFields.contains(key) ||
      _aliases.containsKey(key) ||
      _transportAliases.contains(key);

  static final RegExp _keyPattern = RegExp(r'^[0-9a-fA-F]{64}$');
  static final RegExp _durationPattern = RegExp(r'^\d+[smhd]$');

  /// Приводит карту параметров к каноническим полям allowlist.
  ///
  /// Неизвестные поля не попадают в результат: их отклонит
  /// [ModuleConfigGuard] до запуска, но парсеры подписок не должны тащить
  /// мусор в конфиг модуля.
  static Map<String, dynamic> normalize(Map<String, dynamic> raw) {
    final transportRaw = _first(raw, ['transport', 'net_transport']);
    final transport = _lower(transportRaw) ?? 'datachannel';
    final result = <String, dynamic>{};
    for (final entry in raw.entries) {
      final key = _aliases[entry.key] ?? entry.key;
      if (!allowedFields.contains(key)) continue;
      if (result.containsKey(key) && key != 'direct_rules') continue;
      result[key] = entry.value;
    }
    if (transport == 'seichannel') {
      _moveAlias(raw, result, const ['fps'], 'sei_fps');
      _moveAlias(raw, result, const ['batch'], 'sei_batch_size');
      _moveAlias(raw, result, const ['frag'], 'sei_fragment_size');
      _moveAlias(raw, result, const ['ack-ms', 'ack_ms'], 'sei_ack_timeout_ms');
    }
    if (transport == 'vp8channel') {
      _moveAlias(raw, result, const ['fps'], 'vp8_fps');
      _moveAlias(raw, result, const ['batch'], 'vp8_batch_size');
    }
    if (transport == 'videochannel') {
      _moveAlias(raw, result, const ['fps'], 'video_fps');
    }
    if (result.containsKey('provider')) {
      result['provider'] = _lower(result['provider']);
    }
    for (final key in const ['room_id', 'channel_id', 'key', 'dns_server']) {
      final value = result[key];
      if (value is String) result[key] = value.trim();
    }
    result['transport'] = transport;
    result['udp'] = _bool(result['udp']) ?? false;
    for (final key in const [
      'vp8_fps',
      'vp8_batch_size',
      'sei_fps',
      'sei_batch_size',
      'sei_fragment_size',
      'sei_ack_timeout_ms',
      'video_width',
      'video_height',
      'video_fps',
      'video_qr_size',
      'video_tile_module',
      'video_tile_rs',
      'liveness_interval',
      'liveness_timeout',
      'liveness_failures',
    ]) {
      if (result.containsKey(key)) {
        final parsed = _int(result[key]);
        if (parsed != null) result[key] = parsed;
      }
    }
    if (result.containsKey('debug')) {
      result['debug'] = _bool(result['debug']) ?? false;
    }
    if (result.containsKey('direct_rules')) {
      result['direct_rules'] = _stringList(result['direct_rules']);
    }
    if (result.containsKey('dns_servers')) {
      result['dns_servers'] = _stringList(result['dns_servers']);
    }
    return result;
  }

  /// Проверяет нормализованные параметры и бросает `invalidConfig`.
  static void validate(Map<String, dynamic> config) {
    final normalized = normalize(config);
    final provider = normalized['provider'];
    if (provider is! String || !providers.contains(provider)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC provider is missing or unsupported',
      );
    }
    final transport = normalized['transport'];
    if (transport is! String || !transports.contains(transport)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC transport is unsupported',
      );
    }
    final roomId = normalized['room_id'];
    if (roomId is! String || roomId.trim().isEmpty) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC room_id is required',
      );
    }
    final key = normalized['key'];
    if (key is! String || !_keyPattern.hasMatch(key)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC key must be exactly 64 hex characters',
      );
    }
    final token = normalized['token'];
    if (token != null &&
        (token is! String ||
            token.length > 4096 ||
            token.contains(RegExp(r'[\x00-\x1f\x7f]')))) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC auth token is invalid',
      );
    }
    if (normalized['udp'] == true) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC UDP relay is disabled in this version',
      );
    }
    if (provider == 'none') {
      final url = _nonEmpty(normalized['engine_url']);
      if (url == null || !url.startsWith('http')) {
        throw const TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'OlcRTC provider "none" requires engine_url',
        );
      }
    }
    final channel = _nonEmpty(normalized['channel_id']);
    if (channel != null && channel.length > 256) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC channel_id is too long',
      );
    }
    _validateRange(normalized, 'vp8_fps', 1, 240);
    _validateRange(normalized, 'vp8_batch_size', 1, 1024);
    _validateRange(normalized, 'sei_fps', 1, 240);
    _validateRange(normalized, 'sei_batch_size', 1, 1024);
    _validateRange(normalized, 'sei_fragment_size', 1, 65000);
    _validateRange(normalized, 'sei_ack_timeout_ms', 100, 60000);
    _validateRange(normalized, 'video_width', 16, 4096);
    _validateRange(normalized, 'video_height', 16, 4096);
    _validateRange(normalized, 'video_fps', 1, 240);
    _validateRange(normalized, 'video_qr_size', 1, 4096);
    _validateRange(normalized, 'video_tile_module', 1, 270);
    _validateRange(normalized, 'video_tile_rs', 0, 200);
    _validateRange(normalized, 'liveness_failures', 1, 100);
    _validateRange(normalized, 'liveness_interval', 1, 3600);
    _validateRange(normalized, 'liveness_timeout', 1, 3600);
    final codec = _nonEmpty(normalized['video_codec'])?.toLowerCase();
    if (codec != null && codec != 'qrcode' && codec != 'tile') {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC video_codec must be qrcode or tile',
      );
    }
    final recovery = _nonEmpty(normalized['video_qr_recovery'])?.toLowerCase();
    if (recovery != null &&
        !const {'low', 'medium', 'high', 'highest'}.contains(recovery)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC video_qr_recovery is invalid',
      );
    }
    final maxSession = _nonEmpty(normalized['max_session_duration']);
    if (maxSession != null && !_durationPattern.hasMatch(maxSession)) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC max_session_duration must be like 6h or 30m',
      );
    }
    final direct = normalized['direct_rules'];
    if (direct is List) {
      for (final item in direct) {
        if (item is! String ||
            item.trim().isEmpty ||
            item.contains('\n') ||
            item.contains('\r')) {
          throw const TransportModuleException(
            TransportModuleErrorCode.invalidConfig,
            'OlcRTC direct_rules contains an invalid rule',
          );
        }
      }
    }
    _validateDns(normalized);
  }

  /// Нормализует DNS-сервер в формат `host:port` / `[ipv6]:port`.
  static String normalizeDnsEndpoint(String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC DNS server is empty',
      );
    }
    if (value.startsWith('[')) {
      final end = value.indexOf(']');
      if (end <= 1) {
        throw const TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'OlcRTC DNS server is invalid',
        );
      }
      final host = value.substring(1, end);
      final rest = value.substring(end + 1).trim();
      final port = rest.startsWith(':') ? _port(rest.substring(1)) : 53;
      return '[$host]:$port';
    }
    final colonCount = ':'.allMatches(value).length;
    if (colonCount == 1) {
      final index = value.indexOf(':');
      final host = value.substring(0, index).trim();
      final port = _port(value.substring(index + 1));
      if (host.isEmpty) {
        throw const TransportModuleException(
          TransportModuleErrorCode.invalidConfig,
          'OlcRTC DNS server is invalid',
        );
      }
      return '$host:$port';
    }
    if (colonCount > 1) {
      return '[$value]:53';
    }
    return '$value:53';
  }

  static void _validateDns(Map<String, dynamic> config) {
    final single = _nonEmpty(config['dns_server']);
    if (single != null) normalizeDnsEndpoint(single);
    final list = config['dns_servers'];
    if (list is List) {
      for (final item in list) {
        if (item is! String || item.trim().isEmpty) {
          throw const TransportModuleException(
            TransportModuleErrorCode.invalidConfig,
            'OlcRTC dns_servers contains an invalid entry',
          );
        }
        normalizeDnsEndpoint(item);
      }
    }
  }

  static void _validateRange(
    Map<String, dynamic> config,
    String key,
    int min,
    int max,
  ) {
    if (!config.containsKey(key)) return;
    final value = config[key];
    if (value is! int || value < min || value > max) {
      throw TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC $key must be between $min and $max',
      );
    }
  }

  static int _port(String raw) {
    final port = int.tryParse(raw.trim());
    if (port == null || port < 1 || port > 65535) {
      throw const TransportModuleException(
        TransportModuleErrorCode.invalidConfig,
        'OlcRTC DNS port is invalid',
      );
    }
    return port;
  }

  static void _moveAlias(
    Map<String, dynamic> raw,
    Map<String, dynamic> result,
    List<String> aliases,
    String canonical,
  ) {
    if (result.containsKey(canonical)) return;
    for (final alias in aliases) {
      if (raw.containsKey(alias) && raw[alias] != null) {
        result[canonical] = raw[alias];
        return;
      }
    }
  }

  static Object? _first(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      if (map.containsKey(key) && map[key] != null) return map[key];
    }
    return null;
  }

  static String? _nonEmpty(Object? raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _lower(Object? raw) => _nonEmpty(raw)?.toLowerCase();

  static int? _int(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static bool? _bool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final lower = raw.trim().toLowerCase();
      if (lower == 'true' || lower == '1' || lower == 'yes') return true;
      if (lower == 'false' || lower == '0' || lower == 'no') return false;
    }
    return null;
  }

  static List<String> _stringList(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is String && item.trim().isNotEmpty) item.trim(),
      ];
    }
    if (raw is String) {
      return [
        for (final line in raw.split(RegExp(r'[\r\n,]+')))
          if (line.trim().isNotEmpty) line.trim(),
      ];
    }
    return const <String>[];
  }
}
