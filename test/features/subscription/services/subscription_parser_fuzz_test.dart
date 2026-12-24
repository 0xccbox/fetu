import 'dart:convert';
import 'dart:math';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/features/subscription/services/subscription_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SubscriptionParser fuzz', () {
    test('повреждённый JSON не роняет парсер неожиданными ошибками', () {
      final rnd = Random(20261224);
      for (var i = 0; i < 500; i++) {
        final input = _randomJsonLike(rnd, i);
        _expectOnlyParseOutcome(input);
      }
    });

    test('случайные URI, Base64 и YAML строки безопасны для парсера', () {
      final rnd = Random(424242);
      for (var i = 0; i < 400; i++) {
        final input = _randomTextPayload(rnd, i);
        _expectOnlyParseOutcome(input);
      }
    });

    test('лимит размера подписки отклоняет слишком большой ввод', () {
      final oversized =
          'x' * (SubscriptionConstants.subscriptionMaxBodyBytes + 1);
      expect(
        () => SubscriptionParser.parseDetailedForTesting(oversized),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('Слишком большой размер'),
          ),
        ),
      );
    });

    test('лимит глубины JSON отклоняет вложенные скобки до decode', () {
      final deep = '{"version":2,"name":"x","nodes":[],"extra":'
          '${'[' * (SubscriptionConstants.maxJsonNestingDepth + 1)}'
          '${']' * (SubscriptionConstants.maxJsonNestingDepth + 1)}}';
      expect(
        () => SubscriptionParser.parseDetailedForTesting(deep),
        throwsA(
          isA<SubscriptionParseException>().having(
            (e) => e.message,
            'message',
            contains('вложенность'),
          ),
        ),
      );
    });

    test('скобки внутри строк не считаются вложенностью JSON', () {
      final input = '{"version":2,"name":"${'[{' * 100}","nodes":[]}';
      try {
        SubscriptionParser.parseDetailedForTesting(input);
      } on SubscriptionParseException catch (e) {
        expect(e.message, isNot(contains('вложенность')));
      }
    });
  });
}

void _expectOnlyParseOutcome(String input) {
  try {
    final result = SubscriptionParser.parseDetailedForTesting(input);
    expect(result.subscription.nodes, isNotEmpty);
    expect(result.bodyHeaders, isA<Map<String, String>>());
  } on SubscriptionParseException catch (e) {
    expect(e.message, isNotEmpty);
  } on Object catch (error, stackTrace) {
    fail(
      'Неожиданное исключение ${error.runtimeType} для входа '
      '${_preview(input)}: $error\n$stackTrace',
    );
  }
}

String _preview(String input) {
  final sanitized = input.replaceAll(RegExp(r'\s+'), ' ');
  return sanitized.length <= 300
      ? sanitized
      : '${sanitized.substring(0, 300)}...';
}

String _randomJsonLike(Random rnd, int iteration) {
  if (iteration % 7 == 0) {
    final bytes = List<int>.generate(
      rnd.nextInt(120) + 1,
      (_) => rnd.nextInt(256),
    );
    return utf8.decode(bytes, allowMalformed: true);
  }
  if (iteration % 11 == 0) {
    return _truncatedJson(rnd);
  }
  final buffer = StringBuffer();
  _writeRandomJsonValue(rnd, buffer, 0);
  var result = buffer.toString();
  if (iteration % 5 == 0 && result.isNotEmpty) {
    final cut = rnd.nextInt(result.length);
    result = result.substring(0, cut);
  }
  if (iteration % 3 == 0 && result.isNotEmpty) {
    final pos = rnd.nextInt(result.length);
    result = '${result.substring(0, pos)}${_junkToken(rnd)}'
        '${result.substring(pos)}';
  }
  return result;
}

String _truncatedJson(Random rnd) {
  final base = _randomJsonLike(rnd, 1);
  final length = min(base.length, rnd.nextInt(50) + 1);
  return base.substring(0, length);
}

void _writeRandomJsonValue(Random rnd, StringBuffer out, int depth) {
  final kind = depth >= 3 ? rnd.nextInt(4) : rnd.nextInt(6);
  switch (kind) {
    case 0:
      out.write('null');
    case 1:
      out.write(rnd.nextBool());
    case 2:
      out.write(rnd.nextInt(100000) - 50000);
    case 3:
      out.write(jsonEncode(_randomString(rnd)));
    case 4:
      out.write('[');
      final count = rnd.nextInt(4);
      for (var i = 0; i < count; i++) {
        if (i > 0) out.write(',');
        _writeRandomJsonValue(rnd, out, depth + 1);
      }
      out.write(']');
    default:
      out.write('{');
      const keys = _keys;
      final count = rnd.nextInt(5);
      for (var i = 0; i < count; i++) {
        if (i > 0) out.write(',');
        out.write(jsonEncode(keys[rnd.nextInt(keys.length)]));
        out.write(':');
        _writeRandomJsonValue(rnd, out, depth + 1);
      }
      out.write('}');
  }
}

String _randomString(Random rnd) {
  const alphabet = 'abcXYZ0123-_.:/?#@%[]{}"\\ \n\t'
      'абвгдеёжзийклмнопрстуфхцчшщъыьэюя'
      '漢字🇩🇪😀\u0000\u001f';
  final length = rnd.nextInt(40);
  final buffer = StringBuffer();
  final runes = alphabet.runes.toList(growable: false);
  for (var i = 0; i < length; i++) {
    buffer.writeCharCode(runes[rnd.nextInt(runes.length)]);
  }
  return buffer.toString();
}

String _junkToken(Random rnd) {
  const tokens = [
    '{',
    '}',
    '[',
    ']',
    ':',
    ',',
    '"',
    '\\',
    r'${',
    'null',
    '\u0000',
  ];
  return tokens[rnd.nextInt(tokens.length)];
}

String _randomTextPayload(Random rnd, int iteration) {
  if (iteration % 8 == 3) {
    final inner = rnd.nextBool()
        ? _randomJsonLike(rnd, iteration + 1)
        : _schemes[rnd.nextInt(_schemes.length)] +
            _randomString(rnd).replaceAll('\n', '');
    return base64.encode(utf8.encode(inner));
  }
  if (iteration % 4 == 0) {
    final count = rnd.nextInt(30) + 1;
    final bytes = List<int>.generate(count, (_) => rnd.nextInt(256));
    return base64.encode(bytes);
  }
  if (iteration % 4 == 1) {
    final scheme = _schemes[rnd.nextInt(_schemes.length)];
    final body = _randomString(rnd).replaceAll('\n', '');
    return '$scheme$body';
  }
  final lines = List<String>.generate(rnd.nextInt(5), (index) {
    final scheme = _schemes[rnd.nextInt(_schemes.length)];
    final body = _randomString(rnd).replaceAll('\n', '');
    return '$scheme$body';
  });
  final text = lines.join('\n');
  return iteration.isEven ? text : '$text\n#key: value';
}

const _keys = [
  'version',
  'name',
  'nodes',
  'update',
  'features',
  'split_tunnel',
  'panel_headers',
  'subscription_url',
  'branding',
  'dns',
  'protocols',
  'type',
  'address',
  'port',
  'credentials',
  'required',
];

const _schemes = [
  'vless://',
  'vmess://',
  'ss://',
  'ssr://',
  'trojan://',
  'hysteria2://',
  'hy2://',
  'tuic://',
  'wireguard://',
  'awg://',
  'anytls://',
  'naive+https://',
  'http://',
  'https://',
  'proxies:\n  - ',
  'outbounds:\n  - ',
];
