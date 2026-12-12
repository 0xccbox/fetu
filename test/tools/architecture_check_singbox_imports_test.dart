import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/architecture_check.dart';

void main() {
  late Directory lib;

  setUp(() => lib = Directory.systemTemp.createTempSync('fetu_arch_singbox_'));

  tearDown(() => lib.deleteSync(recursive: true));

  /// Кладёт файл по пути внутри временного `lib` (разделители — как в проекте).
  void write(String relativePath, String content) {
    final file = File(
      '${lib.path}${Platform.pathSeparator}'
      '${relativePath.replaceAll('/', Platform.pathSeparator)}',
    )..createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  test('прямой импорт генератора sing-box в общем коде — ошибка', () async {
    write(
      'features/servers/services/leak.dart',
      "import '../../../connection/services/singbox_routing_builder.dart';\n"
          "import '../models/node.dart';\n",
    );
    write(
      'features/subscription/services/leak_export.dart',
      "export '../../connection/services/singbox_transport_builder.dart';\n",
    );

    final errors = await checkSingBoxImports(libDir: lib);

    expect(errors, hasLength(2));
    // Путь не проверяем целиком: на Windows разделитель — обратный слэш.
    expect(
      errors,
      containsAll([
        allOf(contains('leak.dart:1'), contains('sing-box')),
        allOf(contains('leak_export.dart:1'), contains('sing-box')),
      ]),
    );
  });

  test('разрешено: маршрутизатор и сами генераторы', () async {
    write(
      'features/connection/services/tunnel_config_router.dart',
      "import 'singbox_config_generator.dart';\n",
    );
    write(
      'features/connection/services/singbox_config_generator.dart',
      "import 'singbox_routing_builder.dart';\n"
          "import 'singbox_transport_builder.dart';\n",
    );

    expect(await checkSingBoxImports(libDir: lib), isEmpty);
  });

  test('импорт соседа без пути ловится так же, как с путём', () async {
    // Так писали cascade_relay_resolver и tunnel_platform_bridge: файл лежит
    // в той же папке, и путь перед именем не нужен.
    write(
      'features/connection/services/tunnel_platform_bridge.dart',
      "import 'tunnel_live_switcher.dart';\n"
          "import 'singbox_config_generator.dart';\n",
    );
    write(
      'features/connection/services/cascade_relay_resolver.dart',
      "import 'singbox_extra_outbounds.dart';\n",
    );

    final errors = await checkSingBoxImports(libDir: lib);

    expect(errors, hasLength(2));
    expect(
      errors,
      containsAll([
        allOf(contains('tunnel_platform_bridge.dart:2'), contains('sing-box')),
        allOf(contains('cascade_relay_resolver.dart:1'), contains('sing-box')),
      ]),
    );
  });

  test('core/platform/windows не вправе импортировать генератор', () async {
    // `core` не импортирует `features`: исключения для запуска ядра нет.
    write(
      'core/platform/windows/windows_core_config.dart',
      "import '../../../features/connection/services/"
          "singbox_config_generator.dart';\n",
    );

    expect(await checkSingBoxImports(libDir: lib), hasLength(1));
  });

  test('упоминания в комментариях и именах — не импорт', () async {
    write(
      'features/split_tunnel/models/rule_type.dart',
      '/// Ключ правила в JSON route.rules конфигурации sing-box.\n'
          'class RuleType {\n'
          '  final String singBoxKey;\n'
          '}\n',
    );
    write(
      'features/connection/services/shoes/shoes_config_generator.dart',
      "import 'package:x/singbox_like.dart';\n",
    );

    expect(await checkSingBoxImports(libDir: lib), isEmpty);
  });

  test('пустой проект проходит проверку', () async {
    expect(await checkSingBoxImports(libDir: lib), isEmpty);
  });
}
