import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fetu/core/network/bounded_body_reader.dart';
import 'package:flutter_test/flutter_test.dart';

ResponseBody _body(List<int> chunk, {Map<String, List<String>>? headers}) =>
    ResponseBody(
      Stream<Uint8List>.value(Uint8List.fromList(chunk)),
      200,
      headers: headers ?? const {},
    );

void main() {
  group('readBoundedBody', () {
    test('читает тело в пределах лимита', () async {
      final bytes = await readBoundedBody(_body([1, 2, 3]), 3);
      expect(bytes, [1, 2, 3]);
    });

    test('обрывает чтение при превышении лимита', () async {
      await expectLater(
        readBoundedBody(_body([1, 2, 3, 4]), 3),
        throwsA(isA<ResponseTooLargeException>()),
      );
    });

    test('Content-Length больше лимита отклоняется до чтения', () async {
      await expectLater(
        readBoundedBody(
          _body(
            [
              1,
            ],
            headers: {
              Headers.contentLengthHeader: ['999999'],
            },
          ),
          10,
        ),
        throwsA(isA<ResponseTooLargeException>()),
      );
    });
  });
}
