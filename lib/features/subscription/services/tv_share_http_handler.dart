/// Обработчик браузерных HTTP-подключений для приёма подписки по локальному QR.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/constants/subscription_constants.dart';
import 'subscription_url_policy.dart';
import 'tv_share_protocol.dart';
import 'tv_share_web_page.dart';
import 'vpn_subscription_url.dart';

/// Колбэк чтения очередного чанка из сокета до наступления [deadline].
typedef ChunkReader = Future<Uint8List?> Function(
  StreamIterator<Uint8List> iterator,
  DateTime deadline,
);

/// Обрабатывает одно входящее HTTP-подключение браузера телефона.
abstract final class TvShareHttpHandler {
  /// Разбирает HTTP-запрос от браузера, отдаёт HTML-форму и при валидном `POST`
  /// передаёт очищенный URL подписки в [onAccepted].
  static Future<void> handle({
    required Socket socket,
    required StreamIterator<Uint8List> iterator,
    required Uint8List firstChunk,
    required TvShareEndpoint endpoint,
    required bool preferRu,
    required bool Function() isCompleted,
    required ChunkReader readChunk,
    required Future<void> Function(String url) onAccepted,
  }) async {
    final deadline =
        DateTime.now().add(SubscriptionConstants.tvShareReadTimeout);
    final buffer = BytesBuilder(copy: false)..add(firstChunk);

    TvShareHttpParseResult parsed;
    while (true) {
      parsed = TvShareWebPage.parseRequest(
        buffer.toBytes(),
        maxBytes: SubscriptionConstants.tvShareMaxHttpBytes,
      );
      if (parsed is! TvShareHttpIncomplete) break;
      final chunk = await readChunk(iterator, deadline);
      if (chunk == null) return;
      buffer.add(chunk);
    }

    if (parsed is TvShareHttpMalformed) {
      await _write(
        socket,
        TvShareWebPage.encodeEmptyResponse(
          statusCode: parsed.statusCode,
          reasonPhrase:
              parsed.statusCode == 413 ? 'Payload Too Large' : 'Bad Request',
        ),
      );
      return;
    }

    final req = (parsed as TvShareHttpReady).request;
    final isRu = req.prefersRussian(fallbackRu: preferRu);
    final path = req.target.path;
    if (path == '/favicon.ico') {
      await _write(
        socket,
        TvShareWebPage.encodeEmptyResponse(
          statusCode: 204,
          reasonPhrase: 'No Content',
        ),
      );
      return;
    }
    if (path != TvShareProtocol.webPath &&
        path != '${TvShareProtocol.webPath}/') {
      await _writeHtml(
        socket,
        statusCode: 404,
        reasonPhrase: 'Not Found',
        html: TvShareWebPage.buildNotFoundHtml(isRu: isRu),
      );
      return;
    }
    if (isCompleted()) {
      await _writeHtml(
        socket,
        statusCode: 409,
        reasonPhrase: 'Conflict',
        html: TvShareWebPage.buildConflictHtml(isRu: isRu),
      );
      return;
    }

    if (req.method == 'GET' || req.method == 'HEAD') {
      if (!endpoint.matchesKey(req.target.queryParameters['k'])) {
        await _writeForbidden(
          socket,
          isRu: isRu,
          headOnly: req.method == 'HEAD',
        );
        return;
      }
      await _writeHtml(
        socket,
        statusCode: 200,
        reasonPhrase: 'OK',
        headOnly: req.method == 'HEAD',
        html: TvShareWebPage.buildFormHtml(endpoint: endpoint, isRu: isRu),
      );
      return;
    }

    if (req.method == 'POST') {
      final form = Uri.splitQueryString(
        utf8.decode(req.bodyBytes, allowMalformed: true),
      );
      final suppliedKey = form['k'] ?? req.target.queryParameters['k'];
      if (!endpoint.matchesKey(suppliedKey)) {
        await _writeForbidden(socket, isRu: isRu);
        return;
      }
      final cleanUrl = VpnSubscriptionUrl.sanitizeUrl(form['url'] ?? '');
      if (!SubscriptionUrlPolicy.isAllowed(cleanUrl)) {
        await _writeHtml(
          socket,
          statusCode: 400,
          reasonPhrase: 'Bad Request',
          html: TvShareWebPage.buildFormHtml(
            endpoint: endpoint,
            isRu: isRu,
            prefillUrl: cleanUrl,
            errorMessage: TvShareWebPage.invalidUrlMessage(isRu: isRu),
          ),
        );
        return;
      }
      await _writeHtml(
        socket,
        statusCode: 200,
        reasonPhrase: 'OK',
        html: TvShareWebPage.buildSuccessHtml(isRu: isRu),
      );
      await onAccepted(cleanUrl);
      return;
    }

    await _write(
      socket,
      TvShareWebPage.encodeEmptyResponse(
        statusCode: 405,
        reasonPhrase: 'Method Not Allowed',
      ),
    );
  }

  static Future<void> _writeForbidden(
    Socket socket, {
    required bool isRu,
    bool headOnly = false,
  }) =>
      _writeHtml(
        socket,
        statusCode: 403,
        reasonPhrase: 'Forbidden',
        headOnly: headOnly,
        html: TvShareWebPage.buildForbiddenHtml(isRu: isRu),
      );

  static Future<void> _writeHtml(
    Socket socket, {
    required int statusCode,
    required String reasonPhrase,
    required String html,
    bool headOnly = false,
  }) =>
      _write(
        socket,
        TvShareWebPage.encodeHtmlResponse(
          statusCode: statusCode,
          reasonPhrase: reasonPhrase,
          html: html,
          headOnly: headOnly,
        ),
      );

  static Future<void> _write(Socket socket, Uint8List bytes) async {
    socket.add(bytes);
    await socket.flush();
  }
}
