import 'dart:io';
import 'dart:ui' as ui;

import 'package:fetu/app.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/home_test_harness.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render empty home for screenshot', (tester) async {
    final frame = GlobalKey();
    await setUpHomeDependencies();
    await _loadFont('Roboto', [
      r'C:\Windows\Fonts\segoeui.ttf',
      r'C:\Windows\Fonts\segoeuib.ttf',
    ]);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => 'disconnected',
    );
    addTearDown(() async {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearLocalesTestValue();
      messenger.setMockMethodCallHandler(_channel, null);
      await GetIt.instance.reset();
    });

    await tester.pumpWidget(
      RepaintBoundary(key: frame, child: const FetuApp()),
    );
    // Не используем pumpAndSettle: у главного экрана есть бесконечные
    // анимации (пульсация кнопки), из-за которых тест не завершается.
    await tester.pump(const Duration(seconds: 1));

    await tester.runAsync(() async {
      final boundary =
          frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('screenshot_empty_home.png')
          .writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  });
}
