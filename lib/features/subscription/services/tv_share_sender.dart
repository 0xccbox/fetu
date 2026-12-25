/// Общие события, ошибки и отправитель старого протокола v1 для передачи по Wi-Fi.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';
import 'lan_share_framing.dart';
import 'lan_share_session.dart';
import 'tv_share_protocol.dart';

/// Входящая живая сессия `FTV2` на стороне приёмника (или раздатчика pull-QR).
sealed class IncomingShareEvent {
  const IncomingShareEvent();
}

/// Подключение по готовому ключу из QR-кода (код подтверждения не нужен).
final class IncomingQrSession extends IncomingShareEvent {
  /// Создаёт событие.
  const IncomingQrSession(this.session);

  /// Открытая шифрованная сессия.
  final EncryptedShareSession session;
}

/// Подключение из автопоиска рядом (`X25519`, нужно сверить 4-значный код).
final class IncomingSasSession extends IncomingShareEvent {
  /// Создаёт событие.
  const IncomingSasSession({
    required this.session,
    required this.sasCode,
    required this.peerName,
    required this.peerKind,
    required this.remoteConfirmed,
    this.remoteIp = '',
  });

  /// Открытая шифрованная сессия (ожидает решения пользователя).
  final EncryptedShareSession session;

  /// 4-значный код проверки, одинаковый на обоих экранах.
  final String sasCode;

  /// Имя подключающегося устройства.
  final String peerName;

  /// Тип подключающегося устройства.
  final ShareDeviceKind peerKind;

  /// Завершится `true`, когда отправитель подтвердит совпадение кода.
  final Future<bool> remoteConfirmed;

  /// Адрес источника в памяти только для ограничения повторов (не логируется).
  final String remoteIp;
}

/// Причина сбоя локального обмена между устройствами.
enum TvShareErrorKind {
  /// На устройстве нет локального Wi-Fi/LAN-адреса.
  noLocalNetwork,

  /// Не удалось подключиться к устройству по локальному адресу.
  unreachable,

  /// Устройство отклонило переданный кадр.
  rejected,
}

/// Ошибка обмена подпиской между телефоном и принимающим устройством.
class TvShareException implements Exception {
  /// Создаёт ошибку.
  const TvShareException(this.kind);

  /// Классификация ошибки для локализации в UI.
  final TvShareErrorKind kind;

  @override
  String toString() => 'TvShareException($kind)';
}

/// Провайдер локального IPv4-адреса устройства (переопределяется в тестах).
typedef LanIpv4Resolver = Future<String?> Function();

/// Тонкий адаптер запуска серверного `X25519`-рукопожатия.
abstract final class LanSasHandshakeHost {
  /// Завершает серверную сторону рукопожатия.
  static Future<
      ({
        EncryptedShareSession session,
        String sasCode,
        String peerName,
        ShareDeviceKind peerKind,
        Future<bool> remoteConfirmed,
      })?> accept({
    required Socket socket,
    required StreamIterator<Uint8List> iterator,
    required Uint8List remainder,
    DateTime? deadline,
  }) =>
      EncryptedShareSession.acceptSas(
        socket: socket,
        iterator: iterator,
        initialAfterHeader: remainder,
        deadline: deadline,
      );
}

/// Отправитель ссылки подписки с телефона на телевизор/ПК (старый протокол v1).
abstract final class TvShareSender {
  /// Зашифровывает [subscriptionUrl] и отправляет его в приёмник [endpoint].
  ///
  /// Throws: [TvShareException] если устройство недоступно или отклонило кадр.
  static Future<void> sendUrl({
    required TvShareEndpoint endpoint,
    required String subscriptionUrl,
    Duration connectTimeout = SubscriptionConstants.tvShareConnectTimeout,
    Duration ackTimeout = SubscriptionConstants.tvShareAckTimeout,
  }) async {
    final Uint8List frame;
    try {
      frame = await TvShareProtocol.encodeFrame(subscriptionUrl, endpoint.key);
    } on FormatException {
      throw const TvShareException(TvShareErrorKind.rejected);
    }

    final Socket socket;
    try {
      socket = await EncryptedShareSession.connectAnyHost(
        hosts: endpoint.candidateHosts,
        port: endpoint.port,
        timeout: connectTimeout,
      );
    } on SocketException {
      throw const TvShareException(TvShareErrorKind.unreachable);
    } on TimeoutException {
      throw const TvShareException(TvShareErrorKind.unreachable);
    }

    try {
      socket.add(frame);
      await socket.flush().timeout(lanShareFlushTimeout);
      final ack = await socket.first.timeout(ackTimeout);
      if (ack.isEmpty || ack.first != TvShareProtocol.ackAccepted) {
        throw const TvShareException(TvShareErrorKind.rejected);
      }
    } on TvShareException {
      rethrow;
    } catch (_) {
      throw const TvShareException(TvShareErrorKind.unreachable);
    } finally {
      try {
        await socket.close();
      } catch (_) {}
    }
  }
}
