/// Регрессии desktop-правил: пути, резолвер, загрузка списков и иконки.
library;

import 'dart:typed_data';

import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/features/split_tunnel/controllers/desktop_app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/services/desktop_app_resolver.dart';
import 'package:fetu/features/split_tunnel/services/desktop_path_pattern.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DesktopPathPattern', () {
    test('смешанные разделители Windows и путь с прямыми слэшами', () {
      expect(
        DesktopPathPattern.isInsideFolder(
          'C:/Steam/game.exe',
          r'C:\Steam',
          caseInsensitive: true,
        ),
        isTrue,
      );
      expect(
        DesktopPathPattern.normalizeFolder('C:/Program Files/App/'),
        r'C:\Program Files\App',
      );
    });
  });

  group('DesktopAppResolver', () {
    test('одинаковые имена процессов из разных папок не сливаются', () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'App A',
            executablePath: r'C:\Apps\A\app.exe',
          ),
          DesktopProgramRecord(
            label: 'App B',
            executablePath: r'C:\Apps\B\app.exe',
          ),
        ],
        processes: const [],
      );
      expect(result.apps, hasLength(2));
      expect(
        result.apps.map((e) => e.pathRegex).toList(),
        containsAll([
          r'(?i)^(?:C:\\Apps\\A\\)',
          r'(?i)^(?:C:\\Apps\\B\\)',
        ]),
      );
    });

    test('общие папки .local/bin и Windows другого диска не маскируются',
        () async {
      final linux = DesktopAppResolver(
        caseInsensitivePaths: false,
        readTextFile: (_) async => null,
      );
      final linuxResult = await linux.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Tool',
            executablePath: '/home/me/.local/bin/tool',
          ),
        ],
        processes: const [],
      );
      expect(linuxResult.apps.single.pathRegex, isNull);

      final windows = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final winResult = await windows.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Notepad',
            executablePath: r'D:\Windows\System32\notepad.exe',
          ),
        ],
        processes: const [],
      );
      expect(winResult.apps, isEmpty);
    });

    test('слишком длинное имя процесса не попадает в правило', () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final longName = '${'a' * 130}.exe';
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'App',
            executablePath: r'C:\Apps\App\app.exe',
          ),
        ],
        processes: const [],
      );
      final entry = result.apps.single;
      expect(entry.processNames.contains(longName), isFalse);
    });
  });

  group('DesktopAppPickerController', () {
    test('сбой одного источника не теряет второй и выставляет loadFailed',
        () async {
      var iconCalls = 0;
      final controller = DesktopAppPickerController(
        loadPrograms: () async => throw Exception('registry down'),
        loadProcesses: () async => const [
          DesktopProcessRecord(
            name: 'game.exe',
            executablePath: r'C:\Games\game.exe',
          ),
        ],
        loadIcon: (key) async {
          iconCalls++;
          return null;
        },
        resolver: DesktopAppResolver(
          caseInsensitivePaths: true,
          readTextFile: (_) async => null,
        ),
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.loadFailed, isTrue);
      expect(controller.hasLoaded, isTrue);
      expect(controller.running.single.primaryProcess, 'game.exe');

      expect(await controller.iconFor('missing'), isNull);
      expect(await controller.iconFor('missing'), isNull);
      expect(iconCalls, 2, reason: 'неудачная иконка не кэшируется навсегда');
    });

    test('успешная загрузка помечает hasLoaded и не падает без иконки',
        () async {
      final controller = DesktopAppPickerController(
        loadPrograms: () async => const [
          DesktopProgramRecord(
            label: 'Steam',
            executablePath: r'C:\Steam\steam.exe',
          ),
        ],
        loadProcesses: () async => const [],
        loadIcon: (_) async => Uint8List.fromList([1, 2, 3]),
        resolver: DesktopAppResolver(
          caseInsensitivePaths: true,
          readTextFile: (_) async => null,
        ),
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.loadFailed, isFalse);
      expect(controller.hasLoaded, isTrue);
      final bytes = await controller.iconFor('C:/Steam/steam.exe');
      expect(bytes, [1, 2, 3]);
    });
  });
}
