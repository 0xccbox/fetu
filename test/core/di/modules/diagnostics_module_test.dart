import 'package:fetu/core/di/modules/diagnostics_module.dart';
import 'package:fetu/features/connection/models/connection_state.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:fetu/features/connection/models/tunnel_core_choice.dart';
import 'package:fetu/features/connection/services/tunnel_core_journal.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_storage.dart';

void main() {
  const started = TunnelCoreChoice(
    TunnelCore.shoes,
    TunnelCoreChoiceReason.preferred,
  );

  /// Журнал, в котором последняя начатая сессия шла на shoes.
  TunnelCoreJournal journalWithLastChoice() {
    final journal = TunnelCoreJournal(storage: TestStorage());
    addTearDown(journal.dispose);
    journal.sessionStarted(started);
    return journal;
  }

  group('tunnelCoreForDiagnostics', () {
    test('живая сессия показывает её ядро и причину', () {
      for (final state in [
        ConnectionState.connected,
        ConnectionState.connecting,
        ConnectionState.disconnecting,
      ]) {
        final core = tunnelCoreForDiagnostics(
          realMode: true,
          state: state,
          journal: journalWithLastChoice(),
          nextConnectionCore: () => TunnelCore.singBox,
        );

        expect(core.core, TunnelCore.shoes, reason: '$state');
        expect(core.reason, TunnelCoreChoiceReason.preferred, reason: '$state');
      }
    });

    test('без сессии прошлый выбор не выдаётся за факт', () {
      // После ошибки или отключения туннеля нет: показываем то, что выбрано
      // для следующего подключения, а не ядро неудачной попытки.
      for (final state in [
        ConnectionState.disconnected,
        ConnectionState.error,
      ]) {
        final core = tunnelCoreForDiagnostics(
          realMode: true,
          state: state,
          journal: journalWithLastChoice(),
          nextConnectionCore: () => TunnelCore.singBox,
        );

        expect(core.core, TunnelCore.singBox, reason: '$state');
        expect(core.reason, isNull, reason: '$state');
      }
    });

    test('без записи журнала у живой сессии — ядро для следующей', () {
      final core = tunnelCoreForDiagnostics(
        realMode: true,
        state: ConnectionState.connected,
        journal: TunnelCoreJournal(storage: TestStorage()),
        nextConnectionCore: () => TunnelCore.shoes,
      );

      expect(core.core, TunnelCore.shoes);
      expect(core.reason, isNull);
    });

    test('в режиме mock ядра нет', () {
      final core = tunnelCoreForDiagnostics(
        realMode: false,
        state: ConnectionState.connected,
        journal: journalWithLastChoice(),
        nextConnectionCore: () => TunnelCore.shoes,
      );

      expect(core.core, isNull);
      expect(core.reason, isNull);
    });
  });
}
