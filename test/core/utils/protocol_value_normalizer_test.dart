import 'package:fetu/core/utils/protocol_value_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProtocolValueNormalizer.naiveUdpOverTcp', () {
    test('включает UoT из флага ссылки и оставляет версию 2 по умолчанию', () {
      expect(ProtocolValueNormalizer.naiveUdpOverTcp('1'), isTrue);
      expect(ProtocolValueNormalizer.naiveUdpOverTcp('true'), isTrue);
      expect(ProtocolValueNormalizer.naiveUdpOverTcp(true), isTrue);
      expect(ProtocolValueNormalizer.naiveUdpOverTcp('0'), isNull);
      expect(ProtocolValueNormalizer.naiveUdpOverTcp(false), isNull);
    });

    test('сохраняет версию 1 из объекта и отдельного параметра', () {
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp(
          {'enabled': true, 'version': 1},
        ),
        {'enabled': true, 'version': 1},
      );
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp('1', version: '1'),
        {'enabled': true, 'version': 1},
      );
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp(
          {'enabled': true, 'version': 2},
        ),
        isTrue,
      );
    });

    test('игнорирует выключенный объект и неизвестные типы', () {
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp({'enabled': false}),
        isNull,
      );
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp({'version': 1}),
        isNull,
      );
      expect(ProtocolValueNormalizer.naiveUdpOverTcp([true]), isNull);
      expect(ProtocolValueNormalizer.naiveUdpOverTcp('unknown'), isNull);
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp(
          {'enabled': true, 'version': 9},
        ),
        isNull,
      );
      expect(
        ProtocolValueNormalizer.naiveUdpOverTcp('1', version: '9'),
        isNull,
      );
    });
  });

  group('ProtocolValueNormalizer.httpHeaders', () {
    test('разбирает de-facto URI-строку и сохраняет двоеточие значения', () {
      final headers = ProtocolValueNormalizer.httpHeaders(
        'X-Username: user\r\nX-Password: p:w\r\n\r\n',
      );
      expect(headers, {
        'X-Username': 'user',
        'X-Password': 'p:w',
      });
    });

    test('принимает map со строкой или списком строк из sing-box JSON', () {
      final headers = ProtocolValueNormalizer.httpHeaders({
        'X-One': 'one',
        'X-Many': ['first', 'second'],
      });
      expect(headers, {
        'X-One': 'one',
        'X-Many': ['first', 'second'],
      });
    });

    test('отбрасывает недопустимые имена и значения с переводом строки', () {
      final headers = ProtocolValueNormalizer.httpHeaders({
        'Good': 'ok',
        'Bad Name': 'skip',
        'Padding': 'override-attempt',
        'padding': 'override-attempt',
        'X-Injected': 'value\r\nEvil: 1',
        'X-Null': 'bad\x00value',
        'X-EmptyList': <String>[],
        123: 'skip',
      });
      expect(headers, {'Good': 'ok'});
    });

    test('пустые и нестроковые значения не превращаются в заголовки', () {
      expect(ProtocolValueNormalizer.httpHeaders(''), isNull);
      expect(ProtocolValueNormalizer.httpHeaders({'X-Test': 42}), isNull);
      expect(ProtocolValueNormalizer.httpHeaders(null), isNull);
    });
  });

  group('ProtocolValueNormalizer.naiveQuicCongestionControl', () {
    test('пропускает только алгоритмы, поддерживаемые ядром', () {
      expect(
        ProtocolValueNormalizer.naiveQuicCongestionControl('BBR2'),
        'bbr2',
      );
      expect(
        ProtocolValueNormalizer.naiveQuicCongestionControl('cubic'),
        'cubic',
      );
      expect(
        ProtocolValueNormalizer.naiveQuicCongestionControl('bbr_standard'),
        isNull,
      );
      expect(
        ProtocolValueNormalizer.naiveQuicCongestionControl(42),
        isNull,
      );
    });
  });
}
