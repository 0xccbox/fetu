import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/models/tunnel_core_journal_summary.dart';
import 'package:flutter_test/flutter_test.dart';

const _preferred = TunnelCoreChoice(
  TunnelCore.shoes,
  TunnelCoreChoiceReason.preferred,
);
const _reality = TunnelCoreChoice.fallback(
  TunnelCoreChoiceReason.realityCamouflage,
);
const _routing = TunnelCoreChoice.fallback(
  TunnelCoreChoiceReason.unsupportedRouting,
);

void main() {
  group('TunnelCoreChoice', () {
    test('ключ журнала разбирается обратно для любого ядра и причины', () {
      for (final core in TunnelCore.values) {
        for (final reason in TunnelCoreChoiceReason.values) {
          final choice = TunnelCoreChoice(core, reason);
          expect(TunnelCoreChoice.fromKey(choice.key), choice);
        }
      }
    });

    test('незнакомый ключ пропускается, а не роняет чтение', () {
      expect(TunnelCoreChoice.fromKey('openvpn|preferred'), isNull);
      expect(TunnelCoreChoice.fromKey('shoes|y2k'), isNull);
      expect(TunnelCoreChoice.fromKey('shoes'), isNull);
      expect(TunnelCoreChoice.fromKey(''), isNull);
    });

    test('запасное ядро всегда sing-box', () {
      expect(
        const TunnelCoreChoice.fallback(TunnelCoreChoiceReason.unsupportedDns)
            .core,
        TunnelCore.singBox,
      );
    });

    test('пояснения требует только отказ shoes', () {
      const explained = {
        TunnelCoreChoiceReason.shoesUnavailable,
        TunnelCoreChoiceReason.realityCamouflage,
        TunnelCoreChoiceReason.unsupportedProtocol,
        TunnelCoreChoiceReason.unsupportedRouting,
        TunnelCoreChoiceReason.unsupportedDns,
        TunnelCoreChoiceReason.other,
      };
      for (final reason in TunnelCoreChoiceReason.values) {
        expect(
          reason.isFallback,
          explained.contains(reason),
          reason: '$reason',
        );
      }
    });

    test('равенство учитывает и ядро, и причину', () {
      expect(_preferred, _preferred);
      expect(_preferred, isNot(_reality));
      expect(_preferred.hashCode, isNot(_reality.hashCode));
    });
  });

  group('TunnelCoreJournalSummary', () {
    // Ключ карты переопределяет равенство, поэтому карта — не константа.
    final summary = TunnelCoreJournalSummary(
      counts: {_reality: 2, _preferred: 3, _routing: 1},
    );

    test('итоги складывают причины по ядрам', () {
      expect(summary.total, 6);
      expect(summary.countFor(TunnelCore.shoes), 3);
      expect(summary.countFor(TunnelCore.singBox), 3);
      expect(summary.isEmpty, isFalse);
    });

    test('записи идут по ядру, затем по причине', () {
      expect(
        [for (final entry in summary.entries) entry.key],
        [_reality, _routing, _preferred],
      );
    });

    test('пустой журнал', () {
      expect(TunnelCoreJournalSummary.empty.total, 0);
      expect(TunnelCoreJournalSummary.empty.isEmpty, isTrue);
      expect(TunnelCoreJournalSummary.empty.entries, isEmpty);
    });

    test('строка хранилища разбирается обратно', () {
      final dated = TunnelCoreJournalSummary(
        counts: summary.counts,
        since: DateTime.utc(2026, 12, 11, 12, 30),
      );
      final decoded = TunnelCoreJournalSummary.decode(dated.encode());

      expect(decoded, isNotNull);
      expect(decoded!.counts, dated.counts);
      expect(decoded.since, dated.since);
    });

    test('последний выбор сохраняется и разбирается обратно', () {
      final dated = TunnelCoreJournalSummary(
        counts: summary.counts,
        since: DateTime.utc(2026, 12, 11),
        last: _routing,
      );
      final decoded = TunnelCoreJournalSummary.decode(dated.encode());

      expect(decoded!.last, _routing);
      expect(TunnelCoreJournalSummary.empty.last, isNull);
    });

    test('незнакомый последний выбор не мешает счётчикам', () {
      final decoded = TunnelCoreJournalSummary.decode(
        '{"v":1,"last":"wireguard|preferred","counts":{"shoes|preferred":2}}',
      );

      expect(decoded!.total, 2);
      expect(decoded.last, isNull);
    });

    test('повреждённые и чужие записи дают null или пустой журнал', () {
      const broken = [
        '',
        'null',
        '[]',
        '{не json',
        '{"v":1}',
        '{"counts":3}',
        '{"counts":{"shoes|preferred":"x"}}',
        '{"counts":{"shoes|preferred":0}}',
        '{"counts":{"shoes|preferred":-1}}',
      ];
      for (final raw in broken) {
        final decoded = TunnelCoreJournalSummary.decode(raw);
        expect(decoded?.total ?? 0, 0, reason: raw);
      }
    });
  });
}
