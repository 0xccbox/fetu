import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:fetu/features/subscription/services/subscription_url_rules.dart';

/// Офлайн-линтер подписки для держателей серверов.
///
/// Запуск: `dart run tools/lint_subscription.dart <url|file>`.
/// Разбирает тем же парсером v2, что и приложение, печатает только
/// предупреждения (без ключей и без отправки данных на сторонние сервисы).
/// URL скачивается один раз для локальной проверки; файл читается с диска.
///
/// HTTP-клиент здесь — единственное исключение из правила приложения
/// «только HttpConnectionPool»: это одноразовая CLI-утилита, которая сразу
/// закрывает соединение и завершается.
const int _maxBytes = 4 * 1024 * 1024;

Future<void> main(List<String> args) async {
  if (args.length != 1 || args.single.trim().isEmpty) {
    stderr.writeln(
      'Использование: dart run tools/lint_subscription.dart <url|file>',
    );
    exitCode = 64;
    return;
  }
  final source = args.single.trim();
  try {
    final raw = await _readSource(source);
    final payload = await SubscriptionParser.parseDetailed(raw);
    final warnings = _lint(payload);
    final subscription = payload.subscription;
    final entries = subscription.nodes.fold<int>(
      0,
      (count, node) => count + node.entries.length,
    );
    final protocols = subscription.nodes.fold<int>(
      0,
      (count, node) => count + node.protocols.length,
    );
    stdout.writeln(
      'Узлов: ${subscription.nodes.length}, дверей: $entries, '
      'протоколов: $protocols.',
    );
    if (warnings.isEmpty) {
      stdout.writeln('Подписка в порядке.');
      exitCode = 0;
    } else {
      stdout.writeln('Предупреждений: ${warnings.length}');
      for (final warning in warnings) {
        stdout.writeln('! $warning');
      }
      if (entries > 0) {
        stdout.writeln(
          'Примечание: проверка одинакового SNI у дверей появится после C2.',
        );
      }
      exitCode = 1;
    }
  } on SubscriptionParseException catch (error) {
    stderr.writeln('Ошибка разбора: ${error.message}');
    exitCode = 1;
  } on FormatException catch (error) {
    stderr.writeln('Ошибка: ${error.message}');
    exitCode = 1;
  } on FileSystemException {
    stderr.writeln('Ошибка: не удалось прочитать файл подписки.');
    exitCode = 1;
  } on TimeoutException {
    stderr.writeln('Ошибка: сервер подписки не ответил вовремя.');
    exitCode = 1;
  } on SocketException {
    stderr.writeln('Ошибка: не удалось подключиться к серверу подписки.');
    exitCode = 1;
  } on Object catch (error) {
    stderr.writeln('Ошибка: ${error.runtimeType}');
    exitCode = 1;
  }
}

Future<String> _readSource(String source) async {
  final uri = Uri.tryParse(source);
  if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) {
    if (SubscriptionUrlRules.parse(source) == null) {
      throw const FormatException(
        'Ссылка должна быть https:// с хостом и без логина/пароля.',
      );
    }
    return _download(uri);
  }
  final file = File(source);
  final length = await file.length();
  if (length > _maxBytes) {
    throw const FormatException('Файл подписки больше 4 МБ.');
  }
  return _withoutBom(utf8.decode(await file.readAsBytes()));
}

Future<String> _download(Uri uri) async {
  final client = HttpClient();
  try {
    final request =
        await client.getUrl(uri).timeout(const Duration(seconds: 15));
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/json, text/plain, */*',
    );
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.drain<void>();
      throw FormatException(
        'Сервер подписки ответил HTTP ${response.statusCode}.',
      );
    }
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) {
        throw const FormatException('Ответ подписки больше 4 МБ.');
      }
    }
    return _withoutBom(utf8.decode(bytes));
  } finally {
    client.close(force: true);
  }
}

String _withoutBom(String raw) =>
    raw.startsWith('\uFEFF') ? raw.substring(1) : raw;

List<String> _lint(ParsedSubscriptionPayload payload) {
  final warnings = <String>[];
  final subscription = payload.subscription;
  if (payload.isThirdParty) {
    warnings.add(
      'Сторонний формат (URI/YAML/JSON панели): version и entries '
      'не проверяются; для полной проверки используйте v2.',
    );
  } else if (subscription.version != 2) {
    warnings.add(
      'Укажите "version": 2 (сейчас ${subscription.version}).',
    );
  }
  if (subscription.nodes.isEmpty) {
    warnings.add('Список nodes пуст.');
  }

  final nodeIds = <String>{};
  for (final node in subscription.nodes) {
    final nodeLabel = node.id.trim().isEmpty ? '(без id)' : node.id.trim();
    if (!nodeIds.add(nodeLabel)) {
      warnings.add('Узел $nodeLabel: id повторяется.');
    }
    if (node.protocols.isEmpty) {
      warnings.add('Узел $nodeLabel: нет protocols.');
    }
    final protocolTypes = <String>{
      for (final protocol in node.protocols) protocol.type.toLowerCase(),
    };
    final entryIds = <String>{};
    for (final entry in node.entries) {
      final entryLabel =
          entry.id.trim().isEmpty ? entry.address : entry.id.trim();
      if (entry.id.trim().isEmpty) {
        warnings.add('Узел $nodeLabel: у двери ${entry.address} пустой id.');
      }
      if (!entryIds.add(entryLabel)) {
        warnings.add('Узел $nodeLabel: дверь $entryLabel повторяется.');
      }
      if (entry.ports.isNotEmpty &&
          protocolTypes.isNotEmpty &&
          !entry.ports.keys.any(
            (type) => protocolTypes.contains(type.toLowerCase()),
          )) {
        warnings.add(
          'Узел $nodeLabel, дверь $entryLabel: порты не совпадают '
          'ни с одним типом протокола узла.',
        );
      }
    }
  }
  final entryCount = subscription.nodes.fold<int>(
    0,
    (count, node) => count + node.entries.length,
  );
  if (entryCount > 0) {
    warnings.add(
      'В подписке $entryCount entries; клиент их разбирает, но '
      'переключение дверей выключено до C2 — не полагайтесь на entries '
      'как на failover.',
    );
  }
  return warnings;
}
