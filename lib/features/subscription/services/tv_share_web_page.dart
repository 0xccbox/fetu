/// Локальный HTTP-разбор и HTML-страница передачи подписки с любого телефона.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'tv_share_protocol.dart';

/// Разобранный локальный HTTP-запрос от браузера телефона.
class TvShareHttpRequest {
  /// Создаёт снимок HTTP-запроса.
  const TvShareHttpRequest({
    required this.method,
    required this.target,
    required this.headers,
    required this.bodyBytes,
  });

  /// Метод (`GET`, `POST`, `HEAD`).
  final String method;

  /// Путь и query-параметры запроса.
  final Uri target;

  /// Заголовки в нижнем регистре.
  final Map<String, String> headers;

  /// Тело запроса (для `POST`).
  final Uint8List bodyBytes;

  /// Должен ли ответ быть на русском языке.
  bool prefersRussian({required bool fallbackRu}) {
    final accept = headers['accept-language']?.toLowerCase() ?? '';
    if (accept.isEmpty) return fallbackRu;
    for (final part in accept.split(',')) {
      final tag = part.split(';').first.trim();
      if (tag.startsWith('ru')) return true;
      if (tag.startsWith('en')) return false;
    }
    return fallbackRu;
  }
}

/// Статус буферизации входящего HTTP-запроса.
sealed class TvShareHttpParseResult {
  const TvShareHttpParseResult();
}

/// Запрос ещё не дочитан до конца заголовков или `Content-Length`.
final class TvShareHttpIncomplete extends TvShareHttpParseResult {
  /// Ожидает поступления следующих чанков.
  const TvShareHttpIncomplete();
}

/// Запрос некорректен или превышает допустимый размер.
final class TvShareHttpMalformed extends TvShareHttpParseResult {
  /// Создаёт ошибку разбора с HTTP-кодом.
  const TvShareHttpMalformed(this.statusCode);

  /// HTTP-код ответа (`400` или `413`).
  final int statusCode;
}

/// Запрос успешно прочитан полностью.
final class TvShareHttpReady extends TvShareHttpParseResult {
  /// Создаёт результат с готовым запросом.
  const TvShareHttpReady(this.request);

  /// Разобранный HTTP-запрос.
  final TvShareHttpRequest request;
}

/// Помощники разбора HTTP-запроса и генерации мобильной HTML-страницы.
abstract final class TvShareWebPage {
  static const HtmlEscape _htmlEscape = HtmlEscape(HtmlEscapeMode.attribute);

  /// Разбирает [bytes], проверяя завершённость заголовков и тела по `Content-Length`.
  static TvShareHttpParseResult parseRequest(
    Uint8List bytes, {
    required int maxBytes,
  }) {
    if (bytes.length > maxBytes) {
      return const TvShareHttpMalformed(413);
    }
    final split = _findHeaderEnd(bytes);
    if (split == null) return const TvShareHttpIncomplete();

    final headerText = latin1.decode(bytes.sublist(0, split.headerEnd));
    final lines = headerText.split(RegExp(r'\r?\n'));
    if (lines.isEmpty) return const TvShareHttpMalformed(400);

    final parts = lines.first.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) return const TvShareHttpMalformed(400);
    final method = parts[0].toUpperCase();
    final target = Uri.tryParse(parts[1]);
    if (target == null) return const TvShareHttpMalformed(400);

    final headers = <String, String>{};
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i];
      final colon = line.indexOf(':');
      if (colon <= 0) continue;
      final name = line.substring(0, colon).trim().toLowerCase();
      final value = line.substring(colon + 1).trim();
      headers[name] = value;
    }

    var contentLength = 0;
    final rawLength = headers['content-length'];
    if (rawLength != null) {
      final parsedLength = int.tryParse(rawLength.trim());
      if (parsedLength == null || parsedLength < 0) {
        return const TvShareHttpMalformed(400);
      }
      if (split.bodyStart + parsedLength > maxBytes) {
        return const TvShareHttpMalformed(413);
      }
      contentLength = parsedLength;
    }

    final availableBody = bytes.length - split.bodyStart;
    if (availableBody < contentLength) {
      return const TvShareHttpIncomplete();
    }
    final bodyBytes = Uint8List.sublistView(
      bytes,
      split.bodyStart,
      split.bodyStart + contentLength,
    );
    return TvShareHttpReady(
      TvShareHttpRequest(
        method: method,
        target: target,
        headers: headers,
        bodyBytes: bodyBytes,
      ),
    );
  }

  /// Собирает полный HTTP/1.1 ответ с HTML-документом и `Content-Length` в байтах.
  static Uint8List encodeHtmlResponse({
    required int statusCode,
    required String reasonPhrase,
    required String html,
    bool headOnly = false,
  }) {
    final body = utf8.encode(html);
    final headers = StringBuffer()
      ..write('HTTP/1.1 $statusCode $reasonPhrase\r\n')
      ..write('Content-Type: text/html; charset=utf-8\r\n')
      ..write('Content-Length: ${body.length}\r\n')
      ..write('Cache-Control: no-store\r\n')
      ..write('X-Content-Type-Options: nosniff\r\n')
      ..write(
        "Content-Security-Policy: default-src 'none'; "
        "style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
        "form-action 'self'\r\n",
      )
      ..write('Connection: close\r\n\r\n');
    final headerBytes = ascii.encode(headers.toString());
    if (headOnly) return Uint8List.fromList(headerBytes);
    final out = Uint8List(headerBytes.length + body.length)
      ..setAll(0, headerBytes)
      ..setAll(headerBytes.length, body);
    return out;
  }

  /// Пустой HTTP-ответ без тела (`204`, `405`, `413`).
  static Uint8List encodeEmptyResponse({
    required int statusCode,
    required String reasonPhrase,
  }) =>
      Uint8List.fromList(
        ascii.encode(
          'HTTP/1.1 $statusCode $reasonPhrase\r\n'
          'Content-Length: 0\r\n'
          'Connection: close\r\n\r\n',
        ),
      );

  /// Локализованное сообщение о неверном URL для браузерной формы.
  static String invalidUrlMessage({required bool isRu}) => isRu
      ? 'Введите корректную ссылку подписки (https://...)'
      : 'Enter a valid subscription link (https://...)';

  /// Генерирует мобильную HTML-страницу с кнопкой «Открыть в Fetu» и формой ввода.
  static String buildFormHtml({
    required TvShareEndpoint endpoint,
    required bool isRu,
    String? errorMessage,
    String? prefillUrl,
  }) {
    final title =
        isRu ? 'Передать подписку в Fetu' : 'Send subscription to Fetu';
    final subtitle = isRu
        ? 'Откройте в приложении Fetu или вставьте ссылку из любого приложения (Happ, Telegram и др.).'
        : 'Open in the Fetu app or paste a link copied from any app (Happ, Telegram, etc.).';
    final openFetu = isRu ? 'Открыть в приложении Fetu' : 'Open in Fetu app';
    final openHint = isRu
        ? 'Если Fetu установлен на телефоне — передача пройдёт с шифрованием'
        : 'If Fetu is installed on this phone — uses encrypted transfer';
    final orDivider = isRu ? 'или вставьте ссылку' : 'or paste a link';
    final inputLabel = isRu ? 'Ссылка на подписку' : 'Subscription link';
    final pasteLabel = isRu ? 'Вставить' : 'Paste';
    final sendLabel = isRu ? 'Отправить' : 'Send';
    final manualPasteHint = isRu
        ? 'Нажмите на поле ввода и удерживайте, чтобы вставить ссылку.'
        : 'Tap and hold the input field to paste your link.';
    final footerNote = isRu
        ? 'Отправка по вашей домашней сети Wi-Fi.'
        : 'Sent directly over your local Wi-Fi network.';

    final deepLink = _htmlEscape.convert(endpoint.toUriString());
    final key = _htmlEscape.convert(endpoint.encodedKey);
    final prefill = _htmlEscape.convert(prefillUrl ?? '');
    final errorHtml = errorMessage == null
        ? ''
        : '<div class="err" role="alert">${_htmlEscape.convert(errorMessage)}</div>';

    return _wrapHtml(
      lang: isRu ? 'ru' : 'en',
      title: title,
      body: '''
  <div class="card">
    <div class="badge">Fetu</div>
    <h1>$title</h1>
    <p class="sub">$subtitle</p>
    <a class="btn btn-tonal" href="$deepLink">$openFetu</a>
    <p class="hint">$openHint</p>
    <div class="div"><span>$orDivider</span></div>
    <form method="POST" action="${TvShareProtocol.webPath}">
      <input type="hidden" name="k" value="$key" />
      <label for="sub-url">$inputLabel</label>
      <div class="row">
        <input id="sub-url" name="url" type="url" inputmode="url" placeholder="https://provider.example/sub" value="$prefill" autocomplete="off" autocapitalize="off" spellcheck="false" required />
        <button id="paste-btn" class="btn btn-paste" type="button">$pasteLabel</button>
      </div>
      <p id="paste-tip" class="tip" hidden>$manualPasteHint</p>
      $errorHtml
      <button class="btn btn-primary" type="submit">$sendLabel</button>
    </form>
    <p class="foot">$footerNote</p>
  </div>
  <script>
    (function () {
      var btn = document.getElementById('paste-btn');
      var input = document.getElementById('sub-url');
      var tip = document.getElementById('paste-tip');
      if (!btn || !input) return;
      btn.addEventListener('click', async function () {
        if (navigator.clipboard && navigator.clipboard.readText) {
          try {
            var text = await navigator.clipboard.readText();
            if (text && text.trim()) {
              input.value = text.trim();
              if (tip) tip.hidden = true;
              return;
            }
          } catch (_) {}
        }
        input.focus();
        if (tip) tip.hidden = false;
      });
    })();
  </script>''',
    );
  }

  /// Генерирует HTML-страницу подтверждения успешной отправки.
  static String buildSuccessHtml({required bool isRu}) {
    final title = isRu ? 'Подписка отправлена' : 'Subscription sent';
    final body = isRu
        ? 'Готово! Проверьте экран устройства — подписка уже загружается.'
        : 'Done! Check your device screen — the subscription is loading.';
    return _wrapHtml(
      lang: isRu ? 'ru' : 'en',
      title: title,
      body: '''
  <div class="card center">
    <div class="ok" aria-hidden="true">&#10003;</div>
    <h1>$title</h1>
    <p class="sub">$body</p>
  </div>''',
    );
  }

  /// Страница 404 для неизвестного пути.
  static String buildNotFoundHtml({required bool isRu}) => buildStatusHtml(
        isRu: isRu,
        title: isRu ? 'Страница не найдена' : 'Page not found',
        message: isRu
            ? 'Отсканируйте QR-код на экране ещё раз.'
            : 'Please scan the QR code on the screen again.',
      );

  /// Страница 409, если подписка уже получена.
  static String buildConflictHtml({required bool isRu}) => buildStatusHtml(
        isRu: isRu,
        title: isRu ? 'Ссылка уже передана' : 'Already received',
        message: isRu
            ? 'Приём завершён. При необходимости откройте QR-код повторно.'
            : 'Transfer already completed. Reopen the QR code if needed.',
      );

  /// Страница 403 при неверном ключе.
  static String buildForbiddenHtml({required bool isRu}) => buildStatusHtml(
        isRu: isRu,
        title: isRu ? 'Доступ отклонён' : 'Access denied',
        message: isRu
            ? 'Отсканируйте актуальный QR-код на экране устройства.'
            : 'Scan the active QR code on the device screen.',
      );

  /// Генерирует простую HTML-страницу ошибки (`403`, `404`, `409`).
  static String buildStatusHtml({
    required bool isRu,
    required String title,
    required String message,
  }) =>
      _wrapHtml(
        lang: isRu ? 'ru' : 'en',
        title: title,
        body: '''
  <div class="card center">
    <h1>${_htmlEscape.convert(title)}</h1>
    <p class="sub">${_htmlEscape.convert(message)}</p>
  </div>''',
      );

  static String _wrapHtml({
    required String lang,
    required String title,
    required String body,
  }) =>
      '''<!doctype html>
<html lang="$lang">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>${_htmlEscape.convert(title)}</title>
  <style>
    :root { color-scheme: light dark; --bg:#f8fafc; --card:#ffffff; --fg:#0f172a; --muted:#475569; --border:#e2e8f0; --brand:#00684a; --brand-fg:#ffffff; --tonal:#d6f2e7; --err:#b91c1c; --err-bg:rgba(185,28,28,.08); }
    @media (prefers-color-scheme: dark) {
      :root { --bg:#0b0e14; --card:#1e293b; --fg:#f8fafc; --muted:#94a3b8; --border:#334155; --brand:#10b981; --brand-fg:#0b0e14; --tonal:#07261c; --err:#ef4444; --err-bg:rgba(239,68,68,.12); }
    }
    * { box-sizing: border-box; }
    body { margin:0; padding:20px 16px; min-height:100vh; display:flex; align-items:center; justify-content:center; background:var(--bg); color:var(--fg); font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif; }
    .card { width:100%; max-width:420px; background:var(--card); border:1px solid var(--border); border-radius:22px; padding:24px 20px; }
    .center { text-align:center; }
    .badge { display:inline-block; padding:4px 10px; border-radius:999px; background:var(--tonal); color:var(--brand); font-weight:700; font-size:13px; margin-bottom:10px; }
    h1 { margin:0 0 8px; font-size:21px; line-height:1.25; }
    .sub { margin:0 0 18px; color:var(--muted); font-size:14px; line-height:1.45; }
    .btn { display:flex; align-items:center; justify-content:center; width:100%; min-height:48px; padding:12px 16px; border-radius:999px; font:inherit; font-weight:600; font-size:15px; text-decoration:none; border:none; cursor:pointer; }
    .btn-tonal { background:var(--tonal); color:var(--brand); border:1px solid var(--border); }
    .btn-primary { margin-top:12px; background:var(--brand); color:var(--brand-fg); }
    .btn-paste { width:auto; flex-shrink:0; border-radius:14px; background:var(--tonal); color:var(--brand); padding:0 14px; }
    .hint,.foot,.tip { margin:8px 0 0; color:var(--muted); font-size:12.5px; line-height:1.4; text-align:center; }
    .tip { text-align:left; }
    .div { display:flex; align-items:center; gap:10px; margin:18px 0 14px; color:var(--muted); font-size:12.5px; }
    .div::before,.div::after { content:""; flex:1; height:1px; background:var(--border); }
    label { display:block; font-size:13px; font-weight:600; margin-bottom:6px; }
    .row { display:flex; gap:8px; }
    input[type=url] { flex:1; min-width:0; min-height:48px; padding:10px 12px; border-radius:14px; border:1px solid var(--border); background:transparent; color:var(--fg); font:inherit; font-size:15px; }
    input[type=url]:focus { outline:2px solid var(--brand); border-color:transparent; }
    .err { margin-top:10px; padding:10px 12px; border-radius:12px; background:var(--err-bg); color:var(--err); font-size:13px; }
    .ok { width:52px; height:52px; margin:0 auto 14px; border-radius:999px; background:var(--tonal); color:var(--brand); display:flex; align-items:center; justify-content:center; font-size:26px; font-weight:700; }
  </style>
</head>
<body>
$body
</body>
</html>''';

  static ({int headerEnd, int bodyStart})? _findHeaderEnd(Uint8List bytes) {
    for (var i = 0; i <= bytes.length - 4; i++) {
      if (bytes[i] == 13 &&
          bytes[i + 1] == 10 &&
          bytes[i + 2] == 13 &&
          bytes[i + 3] == 10) {
        return (headerEnd: i, bodyStart: i + 4);
      }
    }
    for (var i = 0; i <= bytes.length - 2; i++) {
      if (bytes[i] == 10 && bytes[i + 1] == 10) {
        return (headerEnd: i, bodyStart: i + 2);
      }
    }
    return null;
  }
}
