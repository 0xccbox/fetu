# Сборка и подключение iOS Network Extension (`PacketTunnel`)

В репозитории готовы:
- `ios/Shared/FetuAppGroup.swift` — App Group `group.com.fetu.app`, Keychain-хранение конфига и бюджет памяти `.srs` (<= 2 МБ на файл, <= 6 МБ суммарно);
- `ios/Runner/VpnMethodChannel.swift` и `ios/Runner/AppDelegate.swift` — мост `com.fetu.app/method_channel` к `NETunnelProviderManager`;
- `ios/PacketTunnel/PacketTunnelProvider.swift` и `ApplePlatformBridge.swift` — интеграция `NEPacketTunnelProvider` + `Libbox` (`sing-box-lx` v1.14.10-lx.57) с `oomKillerEnabled = true`, `with_low_memory` и обработкой memory pressure;
- `tools/build_ios_libbox.sh` — сборка `ios/Frameworks/Libbox.xcframework` из закреплённого коммита `Leadaxe/sing-box-lx` `v1.14.10-lx.57` (`778f0e05...`).

## Шаги на macOS (требуется Apple Developer ID с правом Network Extension)

1. Соберите `Libbox.xcframework`:
   ```bash
   bash tools/build_ios_libbox.sh
   ```
2. Откройте `ios/Runner.xcworkspace` в Xcode:
   - Для таргета **Runner** поднимите `iOS Deployment Target` до `15.0`, включите **Capabilities**: `Personal VPN`, `Network Extensions` (`Packet Tunnel`), `App Groups` (`group.com.fetu.app`), `Keychain Sharing` (`com.fetu.app`), укажите `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements`.
   - Добавьте `ios/Runner/VpnMethodChannel.swift` и `ios/Shared/FetuAppGroup.swift` в Compile Sources таргета **Runner**.
   - Создайте новый target **Network Extension (Packet Tunnel)** с Bundle Identifier `com.fetu.app.PacketTunnel` и Deployment Target `15.0`:
     - замените его `Info.plist` и entitlements на `ios/PacketTunnel/Info.plist` и `ios/PacketTunnel/PacketTunnel.entitlements`;
     - добавьте `ios/PacketTunnel/PacketTunnelProvider.swift`, `ios/PacketTunnel/ApplePlatformBridge.swift` и `ios/Shared/FetuAppGroup.swift` в Compile Sources таргета **PacketTunnel**;
     - прилинкуйте `ios/Frameworks/Libbox.xcframework` к таргетам **Runner** и **PacketTunnel** (Do Not Embed для расширения, Embed & Sign в Runner).
3. Без шага Xcode (`PacketTunnel.appex` внутри `PlugIns/`) `VpnMethodChannel.isVpnAvailable()` честно возвращает `false`.
