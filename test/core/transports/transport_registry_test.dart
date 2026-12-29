import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/transports/transport_descriptor.dart';
import 'package:fetu/core/transports/transport_registry.dart';
import 'package:fetu/features/connection/models/server_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TransportRegistry', () {
    test('каждый ProtocolType имеет паспорт транспорта', () {
      for (final protocol in ProtocolType.values) {
        final descriptor = protocol.transportDescriptor;
        expect(descriptor.id, protocol.name);
        expect(descriptor.displayName, protocol.displayName);
        expect(
          descriptor.supported,
          protocol.coreSupported,
          reason:
              'supported должен совпадать с coreSupported у ${protocol.name}',
        );
        expect(descriptor.defaultPriority, protocol.priority);
      }
    });

    test('идентификаторы транспортов уникальны', () {
      final ids = TransportRegistry.all.map((descriptor) => descriptor.id);
      expect(ids.toSet().length, ids.length);
      for (final descriptor in TransportRegistry.all) {
        expect(TransportRegistry.byId(descriptor.id), same(descriptor));
      }
    });

    test('TrustTunnel и MASQUE — встроенные транспорты с TCP/UDP', () {
      for (final protocol in [ProtocolType.trusttunnel, ProtocolType.masque]) {
        final descriptor = protocol.transportDescriptor;
        expect(descriptor.backend, TransportBackend.core);
        expect(descriptor.supported, isTrue);
        expect(descriptor.capabilities.tcp, isTrue);
        expect(descriptor.capabilities.udp, isTrue);
        expect(descriptor.lifecycle.startupBudget, const Duration(seconds: 20));
      }
      expect(
        ProtocolType.trusttunnel.transportDescriptor.uriSchemes,
        contains('tt'),
      );
      expect(
        ProtocolType.masque.transportDescriptor.uriSchemes,
        contains('masque'),
      );
    });

    test('доступность по платформам и ABI', () {
      expect(
        TransportRegistry.isAvailable(
          'trusttunnel',
          PlatformKind.android,
          androidAbi: 'arm64-v8a',
        ),
        isTrue,
      );
      expect(
        TransportRegistry.isAvailable(
          'trusttunnel',
          PlatformKind.android,
          androidAbi: 'armeabi-v7a',
        ),
        isFalse,
      );
      expect(
        TransportRegistry.isAvailable('trusttunnel', PlatformKind.web),
        isFalse,
      );
      expect(
        TransportRegistry.isAvailable(
          'mieru',
          PlatformKind.android,
          androidAbi: 'arm64-v8a',
        ),
        isFalse,
      );
      final available = TransportRegistry.availableOn(
        PlatformKind.linux,
      );
      expect(available, isNotEmpty);
      expect(
        available.map((descriptor) => descriptor.defaultPriority).toList(),
        orderedEquals(
          [for (final d in available) d.defaultPriority]..sort(),
        ),
      );
    });

    test('политика безопасности: allowlist и редактирование секретов', () {
      const open = TransportSafetyPolicy();
      expect(open.allowsField('anything'), isTrue);
      expect(open.forbidLocalListeners, isTrue);
      const module = TransportSafetyPolicy(
        allowedConfigFields: {'room_id', 'key'},
        redactKeys: {'key'},
      );
      expect(module.allowsField('room_id'), isTrue);
      expect(module.allowsField('profiles'), isFalse);
      expect(module.redactKeys, contains('key'));
      expect(
        ProtocolType.masque.transportDescriptor.safety.redactKeys,
        containsAll(['private_key', 'public_key']),
      );
      expect(
        ProtocolType.trusttunnel.transportDescriptor.safety.redactKeys,
        containsAll(['username', 'password']),
      );
    });

    test('Mieru помечен как неподдерживаемый', () {
      final descriptor = ProtocolType.mieru.transportDescriptor;
      expect(descriptor.supported, isFalse);
      expect(descriptor.lifecycle.autoSelectable, isFalse);
      expect(ProtocolType.mieru.isTransportSupported, isFalse);
    });
  });
}
