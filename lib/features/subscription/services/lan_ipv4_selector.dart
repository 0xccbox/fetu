/// Подбор и ранжирование локальных IPv4-интерфейсов (Wi-Fi/LAN раньше виртуальных).
library;

import 'dart:io';

import '../../../core/constants/subscription_constants.dart';

/// Выбирает лучший локальный IPv4-адрес устройства, минуя виртуальные и сотовые адаптеры.
Future<String?> findBestLanIpv4() async {
  final candidates = await findRankedLanIpv4Candidates();
  return candidates.isEmpty ? null : candidates.first;
}

/// Возвращает отсортированный список локальных IPv4-адресов (лучшие первыми).
Future<List<String>> findRankedLanIpv4Candidates() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
    includeLinkLocal: false,
  );
  return rankLanIpv4Addresses([
    for (final iface in interfaces)
      for (final addr in iface.addresses)
        (interfaceName: iface.name, address: addr.address),
  ]);
}

/// Сортирует уникальные локальные RFC1918 IPv4 по надёжности (Wi-Fi/Ethernet первыми).
///
/// Сотовые интерфейсы (`rmnet`, `ccmni`, `pdp_ip`, `wwan` и др.) и не-RFC1918 адреса
/// исключаются целиком, чтобы QR-код никогда не содержал адрес оператора или внешний IP.
List<String> rankLanIpv4Addresses(
  Iterable<({String interfaceName, String address})> candidates,
) {
  final scored = <({String ip, int score})>[];
  final seen = <String>{};
  for (final entry in candidates) {
    final ip = entry.address.trim();
    if (ip.isEmpty || !isRfc1918Ipv4(ip) || !seen.add(ip)) continue;
    final lowerName = entry.interfaceName.toLowerCase();
    if (_cellularAdapterTokens.any(lowerName.contains)) continue;
    scored.add((ip: ip, score: _scoreLanCandidate(lowerName, ip)));
  }
  scored.sort((a, b) => b.score.compareTo(a.score));
  return scored
      .take(SubscriptionConstants.tvShareMaxHosts)
      .map((e) => e.ip)
      .toList(growable: false);
}

/// Проверяет, что строка — канонический IPv4 с четырьмя десятичными октетами `0..255`.
bool isCanonicalIpv4(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (part.isEmpty || part.length > 3) return false;
    for (final code in part.codeUnits) {
      if (code < 0x30 || code > 0x39) return false;
    }
    if (part.length > 1 && part.startsWith('0')) return false;
    final value = int.parse(part);
    if (value < 0 || value > 255) return false;
  }
  return true;
}

/// Строгая проверка частной домашней сети RFC1918 (`10/8`, `172.16/12`, `192.168/16`).
///
/// Не считает частными `0.0.0.0`, `127.0.0.0/8`, `169.254.0.0/16` и multicast/public IP.
bool isRfc1918Ipv4(String ip) {
  if (!isCanonicalIpv4(ip)) return false;
  final parts = ip.split('.').map(int.parse).toList(growable: false);
  final a = parts[0];
  final b = parts[1];
  return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
}

/// Проверяет, относится ли адрес к локальному loopback `127.0.0.0/8`.
bool isLoopbackIpv4(String ip) => isCanonicalIpv4(ip) && ip.startsWith('127.');

int _scoreLanCandidate(String lowerName, String ip) {
  var score = ip.startsWith('192.168.') || ip.startsWith('10.') ? 100 : 80;
  if (_virtualAdapterTokens.any(lowerName.contains)) {
    score -= 60;
  } else if (_preferredAdapterTokens.any(lowerName.contains)) {
    score += 20;
  }
  return score;
}

const _cellularAdapterTokens = [
  'rmnet',
  'ccmni',
  'pdp_ip',
  'wwan',
  'clat',
  'v4-rmnet',
  'qmap',
  'seth',
  'mbim',
  'cellular',
];

const _virtualAdapterTokens = [
  'vethernet',
  'wsl',
  'hyper-v',
  'virtualbox',
  'vmware',
  'docker',
  'tailscale',
  'zerotier',
  'hamachi',
  'radmin',
  'sing-box',
  'singbox',
  'fetu',
  'clash',
  'mihomo',
  'nekobox',
  'xray',
  'v2ray',
  'awg',
  'amnezia',
  'wireguard',
  'nordlynx',
  'proton',
  'ipsec',
  'ppp',
  'utun',
  'tun',
  'tap',
  'wg',
  'loopback',
  'bluetooth',
];

const _preferredAdapterTokens = [
  'wi-fi',
  'wifi',
  'wlan',
  'ethernet',
  'беспроводн',
  'en0',
  'en1',
  'eth',
];
