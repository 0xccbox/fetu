import 'package:fetu/core/utils/unique_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('uniqueTimestampId', () {
    test('сдвигает метку при совпадении с уже занятым ID', () {
      final first = uniqueTimestampId(
        prefix: 'user:',
        existingIds: const <String>[],
        nowMicros: 1000,
      );
      final second = uniqueTimestampId(
        prefix: 'user:',
        existingIds: <String>{first},
        nowMicros: 1000,
      );
      final third = uniqueTimestampId(
        prefix: 'user:',
        existingIds: <String>{first, second},
        nowMicros: 1000,
      );

      expect(first, 'user:1000');
      expect(second, 'user:1001');
      expect(third, 'user:1002');
    });
  });

  group('dedupeIds', () {
    test('разводит одинаковые ID, сохраняя порядок и первый экземпляр', () {
      final input = [
        (id: 'a', title: 'first'),
        (id: 'a', title: 'second'),
        (id: '', title: 'empty'),
        (id: 'b', title: 'third'),
      ];
      final result = dedupeIds(
        input,
        idOf: (item) => item.id,
        withId: (item, newId) => (id: newId, title: item.title),
        nowMicros: 500,
      );

      expect(result.map((e) => e.title), [
        'first',
        'second',
        'empty',
        'third',
      ]);
      expect(result.map((e) => e.id).toSet(), hasLength(4));
      expect(result.first.id, 'a');
      expect(result[1].id, isNot('a'));
      expect(result[2].id, isNotEmpty);
      expect(result[3].id, 'b');
    });

    test('не меняет список, если дублей нет', () {
      final input = [
        (id: 'a', title: 'one'),
        (id: 'b', title: 'two'),
      ];
      final result = dedupeIds(
        input,
        idOf: (item) => item.id,
        withId: (item, newId) => (id: newId, title: item.title),
      );
      expect(identical(result, input), isTrue);
    });
  });
}
