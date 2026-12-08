import 'package:fetu/features/connection/services/shoes/shoes_yaml.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShoesYaml', () {
    test('block style, 2-space indent, sequences under keys', () {
      final yaml = ShoesYaml.encode([
        {
          'a': 1,
          'b': [
            {
              'c': 'x',
              'd': [1, 2],
            },
          ],
          'e': {'f': true},
          'g': [],
          'h': {},
        },
      ]);
      expect(
        yaml,
        '- a: 1\n'
        '  b:\n'
        '    - c: x\n'
        '      d:\n'
        '        - 1\n'
        '        - 2\n'
        '  e:\n'
        '    f: true\n'
        '  g: []\n'
        '  h: {}\n',
      );
    });

    test('quotes strings that would change meaning in YAML', () {
      expect(ShoesYaml.encode(['abc']), '- abc\n');
      expect(ShoesYaml.encode(['::/0']), '- "::/0"\n');
      expect(ShoesYaml.encode(['443,20000-30000']), '- "443,20000-30000"\n');
      expect(
        ShoesYaml.encode(['2022-blake3-aes-128-gcm']),
        '- 2022-blake3-aes-128-gcm\n',
      );
      expect(ShoesYaml.encode(['123']), '- "123"\n');
      expect(ShoesYaml.encode(['true']), '- "true"\n');
      expect(ShoesYaml.encode(['ERER==:MzM=']), '- "ERER==:MzM="\n');
      expect(ShoesYaml.encode(['a"b']), '- "a\\"b"\n');
      expect(ShoesYaml.encode(['1.2.3.4:443']), '- "1.2.3.4:443"\n');
    });

    test('preserves line breaks and control characters inside strings', () {
      expect(
        ShoesYaml.encode(['a\nb\rc\td\u0000e', '0x10']),
        r'- "a\nb\rc\td\u0000e"' '\n' '- "0x10"\n',
      );
    });

    test('raw scalar is emitted verbatim (device_fd placeholder)', () {
      expect(
        ShoesYaml.encode([
          {'device_fd': const ShoesRawScalar('__FD__')},
        ]),
        '- device_fd: __FD__\n',
      );
    });

    test('null values are skipped, empty top-level list is empty', () {
      expect(
        ShoesYaml.encode([
          {'a': null, 'b': 1},
        ]),
        '- b: 1\n',
      );
      expect(ShoesYaml.encode([]), '[]\n');
    });

    test('non-plain keys are rejected', () {
      expect(
        () => ShoesYaml.encode([
          {'a b': 1},
        ]),
        throwsArgumentError,
      );
    });
  });
}
