/// Автопоиск устройств Fetu рядом в домашней Wi-Fi/LAN-сети без камеры.
///
/// Использует чистый Dart UDP broadcast (`255.255.255.255` + широковещательный
/// адрес подсети) на порту [SubscriptionConstants.lanDiscoveryPort] и общий
/// ref-counted слушатель на порт (исключает потерю маяков из-за `SO_REUSEPORT`
/// балансировки на Android/Linux).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/constants/subscription_constants.dart';
import '../models/share_models.dart';
import 'tv_share_protocol.dart';

const String _beaconAppTag = 'fetu';

/// Чистое кодирование и проверка UDP-маяков (удобно покрывать unit-тестами).
abstract final class LanDiscoveryCodec {
  /// Собирает компактный JSON-маяк.
  static List<int> encodeBeacon({
    required String sessionId,
    required String name,
    required ShareDeviceKind kind,
    required ShareDeviceRole role,
    required int port,
  }) {
    final safeName = sanitizeShareLabel(name, maxRunes: 32);
    final payload = jsonEncode(<String, dynamic>{
      'app': _beaconAppTag,
      'v': 2,
      'id': sessionId,
      'n': safeName,
      'd': DeviceRoleInfo.wireCode(kind),
      'r': role == ShareDeviceRole.receive ? 'rx' : 'tx',
      'p': port,
    });
    return utf8.encode(payload);
  }

  /// Разбирает входящий UDP-пакет и возвращает устройство или `null` при мусоре.
  static NearbyShareDevice? tryDecodeBeacon(
    List<int> data, {
    required String senderAddress,
    required DateTime now,
  }) {
    if (data.isEmpty ||
        data.length > SubscriptionConstants.lanDiscoveryMaxBeaconBytes) {
      return null;
    }
    final parsedAddr = InternetAddress.tryParse(senderAddress);
    if (parsedAddr == null ||
        parsedAddr.type != InternetAddressType.IPv4 ||
        !TvShareEndpoint.isPrivateIpv4(senderAddress)) {
      return null;
    }
    final Map<String, dynamic> map;
    try {
      final decoded = jsonDecode(utf8.decode(data));
      if (decoded is! Map<String, dynamic>) return null;
      map = decoded;
    } catch (_) {
      return null;
    }
    if (map['app'] != _beaconAppTag || map['v'] != 2) return null;
    final id = map['id'];
    final port = map['p'];
    if (id is! String || id.length < 8 || id.length > 48) return null;
    if (port is! int || port < 1 || port > 65535) return null;
    final safeName = map['n'] is String
        ? sanitizeShareLabel(map['n'] as String, maxRunes: 32)
        : '';
    final roleRaw = map['r'];
    final role = roleRaw == 'tx'
        ? ShareDeviceRole.send
        : (roleRaw == 'rx' ? ShareDeviceRole.receive : null);
    if (role == null) return null;
    return NearbyShareDevice(
      sessionId: id,
      name: safeName,
      kind: DeviceRoleInfo.parseKind(
        map['d'] is String ? map['d'] as String : null,
      ),
      role: role,
      hosts: <String>[senderAddress],
      port: port,
      lastSeenAt: now,
    );
  }

  /// Вычисляет предполагаемые широковещательные адреса `/24` для локальных IPv4.
  static List<InternetAddress> broadcastTargets(Iterable<String> localIps) {
    final targets = <String>{'255.255.255.255'};
    for (final ip in localIps) {
      final parts = ip.split('.');
      if (parts.length == 4 && TvShareEndpoint.isPrivateIpv4(ip)) {
        targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
      }
    }
    return [
      for (final address in targets)
        if (InternetAddress.tryParse(address) case final addr?) addr,
    ];
  }

  /// Создаёт случайный одноразовый идентификатор сессии для маяка.
  static String newSessionId([Random? random]) {
    final rng = random ?? Random.secure();
    return List<int>.generate(8, (_) => rng.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}

/// Общий ref-counted UDP-слушатель на порт: доставляет маяк всем активным экранам.
class _SharedDiscoveryHub {
  _SharedDiscoveryHub(this.port);

  final int port;
  final Set<void Function(Datagram)> _listeners = {};
  RawDatagramSocket? _socket;
  Future<void>? _opening;

  static final Map<int, _SharedDiscoveryHub> _hubs = {};
  static const int _maxDatagramsPerTick = 64;

  static Future<_SharedDiscoveryHub?> subscribe(
    int port,
    void Function(Datagram) listener,
  ) async {
    final hub = _hubs.putIfAbsent(port, () => _SharedDiscoveryHub(port));
    hub._listeners.add(listener);
    await hub._ensureOpen();
    if (hub._socket == null) {
      hub._listeners.remove(listener);
      if (hub._listeners.isEmpty) _hubs.remove(port);
      return null;
    }
    return hub;
  }

  Future<void> _ensureOpen() {
    if (_socket != null) return Future<void>.value();
    return _opening ??= _bind().whenComplete(() => _opening = null);
  }

  Future<void> _bind() async {
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        port,
        reuseAddress: true,
        reusePort: Platform.isAndroid ||
            Platform.isLinux ||
            Platform.isMacOS ||
            Platform.isIOS,
      );
      if (_listeners.isEmpty) {
        socket.close();
        return;
      }
      socket.broadcastEnabled = true;
      _socket = socket;
      socket.listen(
        (event) {
          if (event != RawSocketEvent.read) return;
          var drained = 0;
          while (drained < _maxDatagramsPerTick) {
            final datagram = socket.receive();
            if (datagram == null) break;
            drained++;
            for (final listener in List.of(_listeners)) {
              listener(datagram);
            }
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Если порт занят или ОС запретила bind, QR-код остаётся рабочим резервом.
    }
  }

  void unsubscribe(void Function(Datagram) listener) {
    _listeners.remove(listener);
    if (_listeners.isEmpty) {
      _socket?.close();
      _socket = null;
      _hubs.remove(port);
    }
  }
}

/// Управляет отправкой собственного маяка и/или поиском устройств Fetu рядом.
class LanShareDiscovery {
  /// Создаёт службу автопоиска; [port] по умолчанию — [SubscriptionConstants.lanDiscoveryPort].
  LanShareDiscovery({
    this.port = SubscriptionConstants.lanDiscoveryPort,
    this.roleFilter,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        selfSessionId = LanDiscoveryCodec.newSessionId();

  /// UDP-порт обмена маяками.
  final int port;

  /// Если задан, в список попадают только устройства с указанной ролью.
  final ShareDeviceRole? roleFilter;

  /// Одноразовый ID текущей сессии (чтобы не видеть самих себя).
  final String selfSessionId;

  final DateTime Function() _clock;
  final ValueNotifier<List<NearbyShareDevice>> devices =
      ValueNotifier<List<NearbyShareDevice>>(const <NearbyShareDevice>[]);

  static const int _maxTrackedDevices = 32;
  static const int _maxDevicesPerIp = 2;

  // Ключ `sessionId|senderIp` не даёт чужому IP подменить порт/адрес соседа.
  final Map<String, NearbyShareDevice> _seen = <String, NearbyShareDevice>{};
  _SharedDiscoveryHub? _hub;
  RawDatagramSocket? _sendSocket;
  List<InternetAddress> _targets = const <InternetAddress>[];
  List<int>? _beaconPacket;
  Timer? _beaconTimer;
  Timer? _pruneTimer;
  Timer? _emitThrottle;
  bool _dirty = false;
  bool _closed = false;

  /// Запускает прослушивание маяков устройств рядом.
  Future<void> startListening() async {
    if (_closed || _hub != null) return;
    final hub = await _SharedDiscoveryHub.subscribe(port, _onDatagram);
    if (_closed) {
      hub?.unsubscribe(_onDatagram);
      return;
    }
    if (hub == null) return;
    _hub = hub;
    _pruneTimer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => _pruneStale(),
    );
  }

  /// Начинает периодически объявлять открытую сессию в домашней сети.
  Future<void> startAdvertising({
    required String name,
    required ShareDeviceKind kind,
    required ShareDeviceRole role,
    required int tcpPort,
    List<String> localIps = const <String>[],
  }) async {
    if (_closed) return;
    try {
      final socket = _sendSocket ??
          await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      if (_closed) {
        socket.close();
        return;
      }
      socket.broadcastEnabled = true;
      _sendSocket = socket;
      _beaconPacket = LanDiscoveryCodec.encodeBeacon(
        sessionId: selfSessionId,
        name: name,
        kind: kind,
        role: role,
        port: tcpPort,
      );
      _targets = LanDiscoveryCodec.broadcastTargets(localIps);
      _broadcastOnce();
      _beaconTimer?.cancel();
      _beaconTimer = Timer.periodic(
        SubscriptionConstants.lanDiscoveryInterval,
        (_) => _broadcastOnce(),
      );
    } catch (_) {
      // Без broadcast QR-код продолжает работать без сбоев.
    }
  }

  /// Обновляет широковещательные адреса после смены Wi-Fi/сети.
  void updateLocalIps(List<String> localIps) {
    if (_closed) return;
    _targets = LanDiscoveryCodec.broadcastTargets(localIps);
    _broadcastOnce();
  }

  /// Приостанавливает отправку маяка (например, пока идёт активная сессия).
  void stopAdvertising() {
    _beaconTimer?.cancel();
    _beaconTimer = null;
    _beaconPacket = null;
  }

  void _broadcastOnce() {
    final socket = _sendSocket;
    final packet = _beaconPacket;
    if (_closed || socket == null || packet == null) return;
    for (final target in _targets) {
      try {
        socket.send(packet, target, port);
      } catch (_) {
        // Отдельный интерфейс может не поддерживать broadcast — пропускаем.
      }
    }
  }

  void _onDatagram(Datagram datagram) {
    final now = _clock();
    final senderIp = datagram.address.address;
    final decoded = LanDiscoveryCodec.tryDecodeBeacon(
      datagram.data,
      senderAddress: senderIp,
      now: now,
    );
    if (decoded == null || decoded.sessionId == selfSessionId) return;
    if (roleFilter != null && decoded.role != roleFilter) return;

    final key = '${decoded.sessionId}|$senderIp';
    if (!_seen.containsKey(key)) {
      final countForIp = _seen.values
          .where((d) => d.hosts.isNotEmpty && d.hosts.first == senderIp)
          .length;
      if (countForIp >= _maxDevicesPerIp) return;
      if (_seen.length >= _maxTrackedDevices) {
        String? oldestKey;
        DateTime? oldestSeen;
        _seen.forEach((entryKey, device) {
          if (oldestSeen == null || device.lastSeenAt.isBefore(oldestSeen!)) {
            oldestKey = entryKey;
            oldestSeen = device.lastSeenAt;
          }
        });
        if (oldestKey != null) _seen.remove(oldestKey);
      }
    }
    _seen[key] = decoded.copyWith(hosts: <String>[senderIp], lastSeenAt: now);
    _scheduleEmit();
  }

  void _scheduleEmit() {
    if (_closed) return;
    _dirty = true;
    if (_emitThrottle != null) return;
    _emitThrottle = Timer(const Duration(milliseconds: 250), () {
      _emitThrottle = null;
      if (_dirty) {
        _dirty = false;
        _emit();
      }
    });
  }

  void _pruneStale() {
    if (_closed || _seen.isEmpty) return;
    final cutoff =
        _clock().subtract(SubscriptionConstants.lanDiscoveryStaleAfter);
    final before = _seen.length;
    _seen.removeWhere((_, device) => device.lastSeenAt.isBefore(cutoff));
    if (_seen.length != before) _emit();
  }

  void _emit() {
    if (_closed) return;
    final list = _seen.values.toList()
      ..sort((a, b) => b.lastSeenAt.compareTo(a.lastSeenAt));
    devices.value = List<NearbyShareDevice>.unmodifiable(list);
  }

  /// Останавливает маяк и прослушивание, освобождая UDP-сокеты.
  Future<void> dispose() async {
    if (_closed) return;
    _closed = true;
    _beaconTimer?.cancel();
    _pruneTimer?.cancel();
    _emitThrottle?.cancel();
    _hub?.unsubscribe(_onDatagram);
    _hub = null;
    _sendSocket?.close();
    _sendSocket = null;
    devices.dispose();
  }
}
