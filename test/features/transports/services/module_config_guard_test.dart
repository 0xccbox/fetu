import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/transports/transport_descriptor.dart';
import 'package:fetu/core/transports/transport_module_runtime.dart';
import 'package:fetu/features/transports/services/module_config_guard.dart';
import 'package:flutter_test/flutter_test.dart';

TransportDescriptor _moduleDescriptor({
  Set<String>? allowedFields,
  Set<String> redactKeys = const {'key'},
}) =>
    TransportDescriptor(
      id: 'test-module',
      displayName: 'Test module',
      backend: TransportBackend.module,
      moduleId: 'test-module',
      defaultPriority: 20,
      capabilities: const TransportCapabilities(tcp: true, udp: false),
      lifecycle: const TransportLifecycleProfile(
        startupBudget: Duration(seconds: 1),
        autoSelectable: false,
      ),
      safety: TransportSafetyPolicy(
        allowedConfigFields: allowedFields,
        redactKeys: redactKeys,
      ),
      platforms: const {PlatformKind.linux},
    );

void main() {
  group('ModuleConfigGuard', () {
    test('пропускает только поля allowlist', () {
      final descriptor = _moduleDescriptor(
        allowedFields: {'room_id', 'transport', 'key'},
      );
      expect(
        ModuleConfigGuard.sanitize(descriptor, {
          'room_id': 'room-1',
          'transport': 'datachannel',
          'key': 'secret-key',
        }),
        {
          'room_id': 'room-1',
          'transport': 'datachannel',
          'key': 'secret-key',
        },
      );
      expect(
        () => ModuleConfigGuard.validate(descriptor, {
          'room_id': 'room-1',
          'profiles': ['bad'],
        }),
        throwsA(
          isA<TransportModuleException>().having(
            (error) => error.code,
            'code',
            TransportModuleErrorCode.invalidConfig,
          ),
        ),
      );
    });

    test('запрещает listen/bind поля из профиля', () {
      final descriptor = _moduleDescriptor(
        allowedFields: {'listen', 'socks5_port', 'proxy_bind', 'room_id'},
      );
      for (final key in ['listen', 'socks5_port', 'proxy_bind', 'BIND_ADDR']) {
        expect(
          () => ModuleConfigGuard.validate(descriptor, {key: '0.0.0.0'}),
          throwsA(
            isA<TransportModuleException>().having(
              (error) => error.message,
              'message',
              contains('listener'),
            ),
          ),
          reason: 'поле $key должно быть запрещено',
        );
      }
      expect(
        () => ModuleConfigGuard.validate(descriptor, {'room_id': 'room-1'}),
        returnsNormally,
      );
    });

    test('редактирует секреты в логах, включая списки', () {
      final descriptor = _moduleDescriptor(
        redactKeys: {'key', 'tokens', 'empty'},
      );
      const config = {
        'key': 'super-secret-key',
        'tokens': ['token-one', 'token-two'],
        'empty': '',
        'room_id': 'room-1',
      };
      final redacted = ModuleConfigGuard.redact(
        descriptor,
        config,
        'connect key=super-secret-key token-one token-two room-1',
      );
      expect(redacted, 'connect key=*** *** *** room-1');
      expect(
        ModuleConfigGuard.secretValues(descriptor, config),
        containsAll(['super-secret-key', 'token-one', 'token-two']),
      );
      expect(redacted, isNot(contains('super-secret')));
      expect(redacted, isNot(contains('token-one')));
    });

    test('без allowlist пропускает все безопасные поля', () {
      final descriptor = _moduleDescriptor();
      final sanitized = ModuleConfigGuard.sanitize(descriptor, {
        'anything': 1,
        'nested': {'a': 2},
      });
      expect(sanitized, {
        'anything': 1,
        'nested': {'a': 2},
      });
      expect(
        () => ModuleConfigGuard.validate(descriptor, {'local_port': 1080}),
        throwsA(isA<TransportModuleException>()),
      );
    });
  });
}
