/// Бинарное шифрованное кадрирование (`[len:4][nonce:12][ct][mac:16]`) для `FTV2`.
///
/// Поддерживает привязку режима, направления и монотонного номера кадра через
/// `AES-256-GCM AAD` (защита от повтора, перестановки и отражения кадров), а
/// также потоковый буфер `ChunkedByteBuffer` без квадратичного копирования.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'tv_share_protocol.dart';

/// Таймаут сброса буфера сокета при отправке кадра.
const Duration lanShareFlushTimeout = Duration(seconds: 4);

const int _maxRawHandshakeBytes = 4096;
final AesGcm _aesGcm = AesGcm.with256bits();

/// Максимальный допустимый объём буфера рукопожатия + одного кадра.
const int maxBufferedShareBytes =
    TvShareProtocol.maxFrameBytes + _maxRawHandshakeBytes;

/// Формирует `AAD` кадра `FTV2` с режимом, направлением (`c2s`/`s2c`) и номером.
List<int> buildShareFrameAad({
  required int mode,
  required String direction,
  required int seq,
}) =>
    utf8.encode('FTV2|$mode|$direction|$seq');

/// Параллельно пробует все IPv4-адреса и возвращает первый рабочий TCP-сокет.
Future<Socket> connectAnyShareHost({
  required List<String> hosts,
  required int port,
  required Duration timeout,
}) async {
  final cleanHosts = hosts.toSet().toList(growable: false);
  if (cleanHosts.isEmpty) throw const SocketException('No candidate host');
  if (cleanHosts.length == 1) {
    return Socket.connect(cleanHosts.first, port, timeout: timeout);
  }
  final winner = Completer<Socket>();
  var remaining = cleanHosts.length;
  Object? lastError;
  for (final host in cleanHosts) {
    unawaited(() async {
      try {
        final socket = await Socket.connect(host, port, timeout: timeout);
        if (!winner.isCompleted) {
          winner.complete(socket);
        } else {
          socket.destroy();
        }
      } catch (e) {
        lastError = e;
        remaining--;
        if (remaining == 0 && !winner.isCompleted) {
          winner.completeError(
            lastError ?? const SocketException('All hosts unreachable'),
          );
        }
      }
    }());
  }
  return winner.future;
}

/// Шифрует и отправляет JSON-объект поверх TCP-сокета с таймаутом flush.
Future<void> writeEncryptedShareJson(
  Socket socket,
  SecretKey key,
  Map<String, dynamic> jsonMap, {
  List<int> aad = const <int>[],
}) async {
  final clear = utf8.encode(jsonEncode(jsonMap));
  final nonce = _aesGcm.newNonce();
  final box = await _aesGcm.encrypt(
    clear,
    secretKey: key,
    nonce: nonce,
    aad: aad,
  );
  final payloadLen =
      nonce.length + box.cipherText.length + box.mac.bytes.length;
  if (payloadLen > TvShareProtocol.maxFrameBytes) {
    throw const FormatException('Share frame exceeds limit');
  }
  final out = ByteData(4 + payloadLen);
  out.setUint32(0, payloadLen, Endian.big);
  final bytes = out.buffer.asUint8List();
  bytes.setAll(4, nonce);
  bytes.setAll(4 + nonce.length, box.cipherText);
  bytes.setAll(4 + nonce.length + box.cipherText.length, box.mac.bytes);
  socket.add(bytes);
  await socket.flush().timeout(lanShareFlushTimeout);
}

/// Расшифровывает полезную нагрузку кадра и возвращает JSON-карту или `null`.
Future<Map<String, dynamic>?> decryptShareJson(
  Uint8List payload,
  SecretKey key, {
  List<int> aad = const <int>[],
}) async {
  if (payload.length <=
          TvShareProtocol.nonceLengthBytes + TvShareProtocol.macLengthBytes ||
      payload.length > TvShareProtocol.maxFrameBytes) {
    return null;
  }
  final nonce = payload.sublist(0, TvShareProtocol.nonceLengthBytes);
  final macStart = payload.length - TvShareProtocol.macLengthBytes;
  final ct = payload.sublist(TvShareProtocol.nonceLengthBytes, macStart);
  final mac = payload.sublist(macStart);
  try {
    final clear = await _aesGcm.decrypt(
      SecretBox(ct, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
      aad: aad,
    );
    final decoded = jsonDecode(utf8.decode(clear));
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

/// Читает один зашифрованный JSON-кадр из [reader] до [deadline].
Future<Map<String, dynamic>?> readEncryptedShareJson(
  RawShareByteReader reader,
  SecretKey key,
  DateTime deadline, {
  List<int> aad = const <int>[],
}) async {
  final lenBytes = await reader.readExact(4, deadline);
  if (lenBytes == null) return null;
  final len = ByteData.sublistView(lenBytes).getUint32(0, Endian.big);
  if (len <=
          TvShareProtocol.nonceLengthBytes + TvShareProtocol.macLengthBytes ||
      len > TvShareProtocol.maxFrameBytes) {
    return null;
  }
  final payload = await reader.readExact(len, deadline);
  if (payload == null) return null;
  return decryptShareJson(payload, key, aad: aad);
}

/// Потоковый буфер байт с `O(1)` добавлением и извлечением без переаллокаций.
class ChunkedByteBuffer {
  final Queue<Uint8List> _chunks = Queue<Uint8List>();
  int _headOffset = 0;
  int _length = 0;

  /// Общее число непрочитанных байт.
  int get length => _length;

  /// Добавляет новый фрагмент в конец очереди.
  void add(Uint8List chunk) {
    if (chunk.isEmpty) return;
    _chunks.addLast(chunk);
    _length += chunk.length;
  }

  /// Читает первые 4 байта как беззнаковое big-endian целое без извлечения.
  int peekUint32BigEndian() {
    if (_length < 4) {
      throw StateError('Need at least 4 bytes to peek uint32');
    }
    var value = 0;
    var remaining = 4;
    var offset = _headOffset;
    for (final chunk in _chunks) {
      final available = chunk.length - offset;
      final take = available < remaining ? available : remaining;
      for (var i = 0; i < take; i++) {
        value = (value << 8) | chunk[offset + i];
      }
      remaining -= take;
      offset = 0;
      if (remaining == 0) break;
    }
    return value;
  }

  /// Извлекает ровно [count] байт, освобождая полностью прочитанные фрагменты.
  Uint8List takeExact(int count) {
    if (count < 0 || count > _length) {
      throw RangeError.range(count, 0, _length, 'count');
    }
    final out = Uint8List(count);
    var written = 0;
    while (written < count) {
      final head = _chunks.first;
      final available = head.length - _headOffset;
      final needed = count - written;
      final take = available < needed ? available : needed;
      out.setRange(written, written + take, head, _headOffset);
      written += take;
      _headOffset += take;
      _length -= take;
      if (_headOffset >= head.length) {
        _chunks.removeFirst();
        _headOffset = 0;
      }
    }
    return out;
  }

  /// Извлекает весь накопленный остаток и очищает буфер.
  Uint8List takeAll() => _length == 0 ? Uint8List(0) : takeExact(_length);

  /// Очищает все фрагменты.
  void clear() {
    _chunks.clear();
    _headOffset = 0;
    _length = 0;
  }
}

/// Ограниченный по памяти читатель точного числа байт с сохранением остатка.
class RawShareByteReader {
  /// Создаёт читатель поверх [iterator] с ограниченным буфером остатка.
  RawShareByteReader(this._iterator, [List<int>? initial]) {
    if (initial != null && initial.isNotEmpty) {
      if (initial.length > maxBufferedShareBytes) {
        throw const FormatException('Initial share buffer exceeds limit');
      }
      _buf.add(Uint8List.fromList(initial));
    }
  }

  final StreamIterator<Uint8List> _iterator;
  final ChunkedByteBuffer _buf = ChunkedByteBuffer();

  /// Дочитывает ровно [count] байт до [deadline] (или возвращает `null`).
  Future<Uint8List?> readExact(int count, DateTime deadline) async {
    if (count < 0 || count > maxBufferedShareBytes) return null;
    while (_buf.length < count) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) return null;
      final hasNext = await _iterator.moveNext().timeout(remaining);
      if (!hasNext) return null;
      final chunk = _iterator.current;
      final limit =
          count > maxBufferedShareBytes ? count : maxBufferedShareBytes;
      if (_buf.length + chunk.length > limit) {
        return null;
      }
      _buf.add(chunk);
    }
    return _buf.takeExact(count);
  }

  /// Возвращает оставшиеся прочитанные байты и очищает буфер.
  Uint8List takeRemainder() => _buf.takeAll();
}
