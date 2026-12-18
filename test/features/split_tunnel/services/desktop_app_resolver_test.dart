/// Резолвер программ компьютера: пакет Steam (процессы + папка + библиотеки),
/// эвристика Squirrel, Linux-пути, фильтр служебных процессов и поиск.
library;

import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/features/split_tunnel/controllers/desktop_app_picker_controller.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_rule.dart';
import 'package:fetu/features/split_tunnel/services/desktop_app_catalog.dart';
import 'package:fetu/features/split_tunnel/services/desktop_app_resolver.dart';
import 'package:fetu/features/split_tunnel/services/desktop_path_pattern.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DesktopPathPattern', () {
    test('Windows: экранирует путь, добавляет (?i) и якорь', () {
      final pattern = DesktopPathPattern.build(
        [r'C:\Program Files (x86)\Steam'],
        caseInsensitive: true,
      );
      expect(pattern, r'(?i)^(?:C:\\Program Files \(x86\)\\Steam\\)');
    });

    test('несколько папок объединяются через | и дубли убираются', () {
      final pattern = DesktopPathPattern.build(
        [r'C:\Steam', r'D:\SteamLibrary\steamapps', r'C:\Steam'],
        caseInsensitive: true,
      );
      expect(
        pattern,
        r'(?i)^(?:C:\\Steam\\|D:\\SteamLibrary\\steamapps\\)',
      );
    });

    test('Linux: регистр учитывается, разделитель /', () {
      final pattern = DesktopPathPattern.build(
        ['/usr/lib/steam'],
        caseInsensitive: false,
      );
      expect(pattern, '^(?:/usr/lib/steam/)');
    });

    test('корневые и пустые папки отбрасываются', () {
      expect(
        DesktopPathPattern.build(
          ['', '/', r'C:\', r'C:\Steam'],
          caseInsensitive: true,
        ),
        r'(?i)^(?:C:\\Steam\\)',
      );
      expect(DesktopPathPattern.build(const [], caseInsensitive: true), isNull);
    });

    test('parentFolder и baseName работают с обоими разделителями', () {
      expect(
        DesktopPathPattern.parentFolder(
          r'C:\Program Files (x86)\Steam\steam.exe',
        ),
        r'C:\Program Files (x86)\Steam',
      );
      expect(
        DesktopPathPattern.parentFolder('/usr/lib/steam/steam'),
        '/usr/lib/steam',
      );
      expect(DesktopPathPattern.parentFolder(r'C:\steam.exe'), isNull);
      expect(
        DesktopPathPattern.baseName(r'C:\Steam\steamwebhelper.exe'),
        'steamwebhelper.exe',
      );
      expect(
        DesktopPathPattern.baseName('/usr/bin/telegram-desktop'),
        'telegram-desktop',
      );
    });

    test('isInsideFolder учитывает вложенность и регистр', () {
      expect(
        DesktopPathPattern.isInsideFolder(
          r'c:\steam\steamapps\common\game\game.exe',
          r'C:\Steam',
          caseInsensitive: true,
        ),
        isTrue,
      );
      expect(
        DesktopPathPattern.isInsideFolder(
          r'C:\SteamLibrary\game.exe',
          r'C:\Steam',
          caseInsensitive: true,
        ),
        isFalse,
      );
    });
  });

  group('DesktopAppCatalog', () {
    test('находит Steam по процессу и алиасу', () {
      final steam = DesktopAppCatalog.forProcess('steamwebhelper.exe');
      expect(steam?.id, 'steam');
      expect(steam?.aliases, contains('стим'));
      expect(DesktopAppCatalog.forProcess('unknown.exe'), isNull);
    });
  });

  group('DesktopAppResolver', () {
    test('Steam: процессы, папка установки и библиотека с другого диска',
        () async {
      const vdf = '''
"libraryfolders"
{
  "0"
  {
    "path"    "C:\\\\Program Files (x86)\\\\Steam"
  }
  "1"
  {
    "path"    "D:\\\\SteamLibrary"
  }
}
''';
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (path) async =>
            path.endsWith('libraryfolders.vdf') ? vdf : null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Steam',
            executablePath: r'C:\Program Files (x86)\Steam\steam.exe',
          ),
        ],
        processes: const [
          DesktopProcessRecord(
            name: 'steamwebhelper.exe',
            executablePath:
                r'C:\Program Files (x86)\Steam\bin\steamwebhelper.exe',
          ),
          DesktopProcessRecord(
            name: 'game.exe',
            executablePath: r'D:\SteamLibrary\steamapps\common\Game\game.exe',
            description: 'Cool Game',
          ),
          DesktopProcessRecord(
            name: 'sing-box.exe',
            executablePath: r'C:\Program Files\Fetu\sing-box.exe',
          ),
        ],
      );

      final steam = result.apps.single;
      expect(steam.label, 'Steam');
      expect(steam.isRunning, isTrue);
      expect(steam.processNames, contains('steam.exe'));
      expect(steam.processNames, contains('steamwebhelper.exe'));
      expect(steam.processNames, contains('GameOverlayUI.exe'));
      expect(steam.searchTerms, contains('стим'));
      expect(steam.pathRegex, contains(r'C:\\Program Files \(x86\)\\Steam\\'));
      expect(steam.pathRegex, contains(r'D:\\SteamLibrary\\steamapps\\'));

      final running = result.running.single;
      expect(running.primaryProcess, 'game.exe');
      expect(running.label, 'Cool Game');
      expect(running.isRunning, isTrue);
    });

    test('Squirrel-папка Discord app-x.y.z поднимается до корня', () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Discord',
            executablePath:
                r'C:\Users\Me\AppData\Local\Discord\app-1.0.9012\Discord.exe',
          ),
        ],
        processes: const [],
      );

      final discord = result.apps.single;
      expect(
        discord.pathRegex,
        r'(?i)^(?:C:\\Users\\Me\\AppData\\Local\\Discord\\)',
      );
      expect(discord.processNames, contains('Update.exe'));
    });

    test('Linux: путь без (?i), Telegram по алиасу, системные процессы скрыты',
        () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: false,
        homeDirectory: '/home/user',
        readTextFile: (_) async => null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Telegram Desktop',
            executablePath: '/home/user/apps/telegram/Telegram',
          ),
        ],
        processes: const [
          DesktopProcessRecord(
            name: 'Telegram',
            executablePath: '/home/user/apps/telegram/Telegram',
          ),
          DesktopProcessRecord(
            name: 'systemd',
            executablePath: '/usr/lib/systemd/systemd',
          ),
          DesktopProcessRecord(
            name: 'fetu',
            executablePath: '/opt/fetu/fetu',
          ),
        ],
      );

      final telegram = result.apps.single;
      expect(telegram.processNames.first, 'Telegram');
      expect(telegram.pathRegex, '^(?:/home/user/apps/telegram/)');
      expect(telegram.isRunning, isTrue);
      expect(result.running, isEmpty);
    });

    test('шумные программы (unins, setup) и системные пути отбрасываются',
        () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Uninstall',
            executablePath: r'C:\Apps\unins000.exe',
          ),
          DesktopProgramRecord(
            label: 'System Tool',
            executablePath: r'C:\Windows\System32\notepad.exe',
          ),
          DesktopProgramRecord(
            label: 'File',
            executablePath: r'C:\Apps\readme.txt',
          ),
          DesktopProgramRecord(
            label: 'Microsoft Visual C++ Redistributable',
            executablePath: r'C:\Apps\vcredist_x86.exe',
          ),
          DesktopProgramRecord(
            label: 'EA Updater',
            executablePath: r'C:\EA\EAUpdater.exe',
          ),
          DesktopProgramRecord(
            label: 'Python installer',
            executablePath: r'C:\Apps\python-3.15.2-amd64.exe',
          ),
          DesktopProgramRecord(
            label: 'Setup - Back up',
            executablePath: r'C:\Apps\PeaceSetup.exe',
          ),
        ],
        processes: const [],
      );
      expect(result.apps, isEmpty);
    });

    test('общие папки не становятся маской (/usr/bin, Desktop, Program Files)',
        () async {
      final linux = DesktopAppResolver(
        caseInsensitivePaths: false,
        readTextFile: (_) async => null,
      );
      final linuxResult = await linux.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Firefox',
            executablePath: '/usr/bin/firefox',
          ),
          DesktopProgramRecord(
            label: 'My Tool',
            executablePath: '/opt/mytool/mytool',
          ),
        ],
        processes: const [],
      );
      final firefox = linuxResult.apps
          .firstWhere((entry) => entry.primaryProcess == 'firefox');
      expect(firefox.pathRegex, isNull);
      expect(firefox.processNames, contains('firefox'));
      final myTool = linuxResult.apps
          .firstWhere((entry) => entry.primaryProcess == 'mytool');
      expect(myTool.pathRegex, '^(?:/opt/mytool/)');

      final windows = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final windowsResult = await windows.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'Desktop Tool',
            executablePath: r'C:\Users\Me\Desktop\tool.exe',
          ),
          DesktopProgramRecord(
            label: 'My App',
            executablePath: r'C:\Program Files\MyApp\myapp.exe',
          ),
        ],
        processes: const [],
      );
      final tool = windowsResult.apps
          .firstWhere((entry) => entry.primaryProcess == 'tool.exe');
      expect(tool.pathRegex, isNull);
      final app = windowsResult.apps
          .firstWhere((entry) => entry.primaryProcess == 'myapp.exe');
      expect(app.pathRegex, contains(r'C:\\Program Files\\MyApp\\'));
    });

    test('процесс из той же папки добавляется к программе', () async {
      final resolver = DesktopAppResolver(
        caseInsensitivePaths: true,
        readTextFile: (_) async => null,
      );
      final result = await resolver.resolve(
        programs: const [
          DesktopProgramRecord(
            label: 'My App',
            executablePath: r'C:\Apps\MyApp\myapp.exe',
          ),
        ],
        processes: const [
          DesktopProcessRecord(
            name: 'myapp_helper.exe',
            executablePath: r'C:\Apps\MyApp\myapp_helper.exe',
          ),
        ],
      );

      final app = result.apps.single;
      expect(app.processNames, contains('myapp_helper.exe'));
      expect(result.running, isEmpty);
    });
  });

  group('DesktopAppPickerController', () {
    test('загружает, ищет по-русски и переключает запущенные', () async {
      final controller = DesktopAppPickerController(
        loadPrograms: () async => const [
          DesktopProgramRecord(
            label: 'Steam',
            executablePath: r'C:\Steam\steam.exe',
          ),
          DesktopProgramRecord(
            label: 'Telegram',
            executablePath: r'C:\Telegram\Telegram.exe',
          ),
        ],
        loadProcesses: () async => const [
          DesktopProcessRecord(
            name: 'game.exe',
            executablePath: r'C:\Steam\steamapps\common\Game\game.exe',
          ),
        ],
        loadIcon: (_) async => null,
        resolver: DesktopAppResolver(
          caseInsensitivePaths: true,
          readTextFile: (_) async => null,
        ),
      );
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.isLoading, isFalse);
      expect(controller.apps, hasLength(2));
      expect(controller.running.single.primaryProcess, 'game.exe');

      controller.setSearchQuery('стим');
      expect(controller.filteredApps.single.label, 'Steam');

      controller.setSearchQuery('');
      controller.setShowRunning(true);
      expect(controller.showRunning, isTrue);
      expect(controller.filteredRunning, hasLength(1));

      final fallback = controller.entryForRule(
        const SplitRule(
          id: 'user:process:steam.exe',
          type: RuleType.process,
          pattern: 'steam.exe, steamwebhelper.exe',
          action: RuleAction.direct,
        ),
      );
      expect(fallback.label, 'Steam');
      expect(fallback.processNames, contains('steam.exe'));
      expect(fallback.processNames, contains('steamwebhelper.exe'));

      final unknown = controller.entryForRule(
        const SplitRule(
          id: 'user:process:mytool.exe',
          type: RuleType.process,
          pattern: 'mytool.exe, mytool-helper.exe',
          action: RuleAction.proxy,
        ),
      );
      expect(unknown.label, 'mytool.exe');
      expect(unknown.processNames, ['mytool.exe', 'mytool-helper.exe']);
    });
  });
}
