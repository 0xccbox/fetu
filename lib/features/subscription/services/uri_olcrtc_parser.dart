/// Разбор ссылок `olcrtc://` (URI v1 Ghostlane fork).
///
/// Формат: `olcrtc://<Provider>?<Transport>[<key=value&...>]@<RoomID>#<Key>$<MIMO>`.
/// Ключ — ровно 64 hex-символа; транспорт по умолчанию `datachannel`.
library;

import '../models/subscription_node.dart';
import 'panel_extra_protocol_parser.dart';
import 'uri_node_merger.dart';
import 'uri_parse_utils.dart';

/// Парсер `olcrtc://`-ссылок.
class UriOlcRtcParser {
  const UriOlcRtcParser._();

  /// Разбирает строку; `null` для битых или небезопасных ссылок.
  static SubscriptionNode? parse(String line) {
    final trimmed = line.trim();
    if (trimmed.contains(RegExp(r'[\x00-\x1f\x7f]'))) return null;
    if (!trimmed.toLowerCase().startsWith('olcrtc://')) return null;
    var body = trimmed.substring('olcrtc://'.length);

    String? mimo;
    final dollar = body.indexOf(r'$');
    if (dollar >= 0) {
      mimo = UriParseUtils.safeDecode(body.substring(dollar + 1)).trim();
      body = body.substring(0, dollar);
    }
    final hash = body.lastIndexOf('#');
    if (hash < 0) return null;
    final key = body.substring(hash + 1).trim();
    body = body.substring(0, hash);
    final at = body.lastIndexOf('@');
    if (at < 0) return null;
    final roomRaw = body.substring(at + 1).trim();
    final left = body.substring(0, at);
    final question = left.indexOf('?');
    if (question <= 0) return null;
    final provider = left.substring(0, question).trim().toLowerCase();
    final rest = left.substring(question + 1).trim();
    if (provider.isEmpty || roomRaw.isEmpty || key.isEmpty) return null;

    var transport = rest;
    var paramsRaw = '';
    final lt = rest.indexOf('<');
    if (lt >= 0) {
      final gt = rest.lastIndexOf('>');
      if (gt <= lt) return null;
      transport = rest.substring(0, lt).trim();
      paramsRaw = rest.substring(lt + 1, gt).trim();
      if (rest.substring(gt + 1).trim().isNotEmpty) return null;
    }
    transport = transport.toLowerCase();
    if (transport.isEmpty) return null;
    final credentials = <String, dynamic>{
      'provider': provider,
      'transport': transport,
      'room_id': UriParseUtils.safeDecode(roomRaw),
      'key': key,
    };
    if (paramsRaw.isNotEmpty &&
        !_parseParams(paramsRaw, transport, credentials)) {
      return null;
    }
    final fallbackName = '$provider ${credentials['room_id']}';
    final name = UriNodeMerger.cleanNodeName(
      (mimo == null || mimo.isEmpty) ? fallbackName : mimo,
    );
    return PanelExtraProtocolParser.parseOlcRtc(
      credentials,
      name: name.isEmpty ? fallbackName : name,
    );
  }

  static bool _parseParams(
    String raw,
    String transport,
    Map<String, dynamic> target,
  ) {
    for (final part in raw.split('&')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final eq = trimmed.indexOf('=');
      if (eq <= 0) return false;
      final key = UriParseUtils.safeDecode(trimmed.substring(0, eq)).trim();
      final value = UriParseUtils.safeDecode(trimmed.substring(eq + 1)).trim();
      final mapped = _mapKey(transport, key);
      if (mapped == null) return false;
      if (_intKeys.contains(mapped)) {
        final parsed = int.tryParse(value);
        if (parsed == null) return false;
        target[mapped] = parsed;
      } else {
        target[mapped] = value;
      }
    }
    return true;
  }

  static const Set<String> _intKeys = {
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
  };

  static String? _mapKey(String transport, String key) {
    final lower = key.toLowerCase();
    if (transport == 'vp8channel') {
      if (lower == 'vp8-fps' || lower == 'vp8_fps') return 'vp8_fps';
      if (lower == 'vp8-batch' || lower == 'vp8_batch') {
        return 'vp8_batch_size';
      }
    }
    if (transport == 'seichannel') {
      if (lower == 'fps') return 'sei_fps';
      if (lower == 'batch') return 'sei_batch_size';
      if (lower == 'frag') return 'sei_fragment_size';
      if (lower == 'ack-ms' || lower == 'ack_ms') return 'sei_ack_timeout_ms';
    }
    if (transport == 'videochannel') {
      if (lower == 'fps') return 'video_fps';
      if (lower == 'video-w' || lower == 'video_width') return 'video_width';
      if (lower == 'video-h' || lower == 'video_height') return 'video_height';
      if (lower == 'video-fps' || lower == 'video_fps') return 'video_fps';
      if (lower == 'video-codec' || lower == 'video_codec') {
        return 'video_codec';
      }
      if (lower == 'video-qr-size' || lower == 'video_qr_size') {
        return 'video_qr_size';
      }
      if (lower == 'video-qr-recovery' || lower == 'video_qr_recovery') {
        return 'video_qr_recovery';
      }
      if (lower == 'video-tile-module' || lower == 'video_tile_module') {
        return 'video_tile_module';
      }
      if (lower == 'video-tile-rs' || lower == 'video_tile_rs') {
        return 'video_tile_rs';
      }
    }
    if (lower == 'fps') return transport == 'seichannel' ? 'sei_fps' : null;
    if (lower == 'batch') {
      return transport == 'seichannel' ? 'sei_batch_size' : null;
    }
    return null;
  }
}
