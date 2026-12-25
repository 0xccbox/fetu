import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const requiredTags = <String>{
    'with_gvisor',
    'with_quic',
    'with_wireguard',
    'with_utls',
    'with_naive_outbound',
    'http2legacy',
    'badlinkname',
    'tfogo_checklinkname0',
    'with_xhttp',
    'with_awg',
    'with_lx_command',
    'with_lx_chain',
    'with_lx_idle_suspend',
    'with_lx_impair',
  };
  const forbiddenTags = <String>{
    'with_clash_api',
    'with_lxd',
    'with_openvpn',
    'with_openconnect',
    'with_trusttunnel',
    'with_tailscale',
  };

  String read(String path) => File(path).readAsStringSync();

  test('канонический набор тегов libbox соответствует возможностям lx.60', () {
    final raw = read('tools/singbox_lx_libbox_tags.txt').trim();
    final tags = raw.split(',').toSet();
    expect(raw.split(',').length, tags.length, reason: 'дубли тегов');
    expect(tags, requiredTags);
    expect(tags.intersection(forbiddenTags), isEmpty);
  });

  test('сборочные скрипты читают канонический набор тегов', () {
    final android = read('tools/build_android_libbox.ps1');
    expect(android, contains('singbox_lx_libbox_tags.txt'));
    expect(android, contains('with_naive_outbound'));
    expect(android, contains('with_low_memory,grpcnotrace'));
    // NaiveProxy включён по умолчанию как в официальном AAR; отключается явно.
    expect(android, contains(r'[switch]$WithoutNaive'));
    expect(
      android,
      contains(r'if ($WithoutNaive -and -not $IncludeNaive) {'),
    );

    final ios = read('tools/build_ios_libbox.sh');
    expect(ios, contains('singbox_lx_libbox_tags.txt'));
    expect(ios, contains('with_dhcp,grpcnotrace,with_low_memory'));
  });
}
