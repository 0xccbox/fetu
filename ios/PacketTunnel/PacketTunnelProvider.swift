import Foundation
import Libbox
import NetworkExtension
import os

/// iOS NetworkExtension (PacketTunnel): запуск и live-reload sing-box в жёстком бюджете памяти 15–50 МБ.
final class PacketTunnelProvider: NEPacketTunnelProvider {
  private static let minFreeMemoryBytes = 8 * 1024 * 1024

  private let workQueue = DispatchQueue(label: "com.fetu.app.tunnel")
  private var commandServer: LibboxCommandServer?
  private var bridge: ApplePlatformBridge?
  private var memoryPressureSource: DispatchSourceMemoryPressure?
  private var lastConfigJson: String?
  private var killSwitchEnabled = false
  private var inKillSwitchHold = false

  override func startTunnel(
    options: [String: NSObject]?,
    completionHandler: @escaping (Error?) -> Void
  ) {
    workQueue.async { [weak self] in
      guard let self else { return }
      let configJson = (options?["config"] as? String) ?? FetuAppGroup.loadConfigFromKeychain()
      let ks = (options?["killSwitch"] as? NSNumber)?.boolValue ?? false
      self.killSwitchEnabled = ks
      self.inKillSwitchHold = false

      guard let configJson, !configJson.isEmpty else {
        completionHandler(self.makeError(10, "Missing sing-box configuration"))
        return
      }
      if !FetuAppGroup.validateRuleSetBudget(configJson: configJson) {
        FetuAppGroup.saveErrorState(code: "srs_memory_limit_exceeded")
        completionHandler(self.makeError(11, "Rule-set size exceeds iOS NetworkExtension budget"))
        return
      }
      let availableMem = os_proc_available_memory()
      if availableMem > 0 && availableMem < Self.minFreeMemoryBytes {
        FetuAppGroup.saveErrorState(code: "memory_pressure")
        completionHandler(self.makeError(12, "Insufficient iOS extension memory headroom"))
        return
      }

      do {
        try self.setupLibbox()
        let bridge = ApplePlatformBridge(provider: self, killSwitchEnabled: ks)
        self.bridge = bridge

        var err: NSError?
        guard let server = LibboxNewCommandServer(bridge, bridge, &err) else {
          throw err ?? self.makeError(13, "Failed to create CommandServer")
        }
        try server.start()
        let overrideOpts = LibboxOverrideOptions()
        try server.startOrReloadService(configJson, options: overrideOpts)

        self.commandServer = server
        self.lastConfigJson = configJson
        FetuAppGroup.saveErrorState(code: nil)
        self.startMemoryPressureWatcher()
        completionHandler(nil)
      } catch {
        FetuAppGroup.saveErrorState(code: "start_failed")
        self.cleanupCore()
        completionHandler(error)
      }
    }
  }

  override func stopTunnel(
    with reason: NEProviderStopReason,
    completionHandler: @escaping () -> Void
  ) {
    workQueue.async { [weak self] in
      self?.stopMemoryPressureWatcher()
      self?.cleanupCore()
      if reason == .userInitiated || reason == .providerDisabled {
        FetuAppGroup.saveErrorState(code: nil)
      }
      completionHandler()
    }
  }

  override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
    workQueue.async { [weak self] in
      guard let self else {
        completionHandler?(nil)
        return
      }
      guard let json = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any],
            let action = json["action"] as? String
      else {
        completionHandler?(self.encodeReply(["ok": false, "error": "invalid_request"]))
        return
      }

      switch action {
      case "reload":
        let ks = json["killSwitch"] as? Bool
        if let ks {
          self.killSwitchEnabled = ks
          self.bridge?.updateKillSwitch(ks)
        }
        guard let cfg = json["config"] as? String,
              FetuAppGroup.validateRuleSetBudget(configJson: cfg)
        else {
          completionHandler?(self.encodeReply(["ok": false, "error": "invalid_config"]))
          return
        }
        do {
          try self.commandServer?.startOrReloadService(cfg, options: LibboxOverrideOptions())
          self.lastConfigJson = cfg
          self.inKillSwitchHold = false
          FetuAppGroup.saveErrorState(code: nil)
          completionHandler?(self.encodeReply(["ok": true]))
        } catch {
          if let fallback = self.lastConfigJson {
            try? self.commandServer?.startOrReloadService(fallback, options: LibboxOverrideOptions())
          }
          completionHandler?(self.encodeReply(["ok": false, "error": "reload_failed"]))
        }

      case "setKillSwitch":
        let enabled = json["enabled"] as? Bool ?? false
        self.killSwitchEnabled = enabled
        self.bridge?.updateKillSwitch(enabled)
        completionHandler?(self.encodeReply(["ok": true, "enabled": enabled]))

      case "holdKillSwitch":
        self.enterBlackholeHold()
        completionHandler?(self.encodeReply(["ok": true, "killSwitchActive": true]))

      case "metrics":
        completionHandler?(self.encodeReply([
          "status": self.inKillSwitchHold ? "error" : "connected",
          "uploadBytes": 0,
          "downloadBytes": 0,
          "uploadSpeed": 0,
          "downloadSpeed": 0,
          "ping": 0,
        ]))

      default:
        completionHandler?(self.encodeReply(["ok": false, "error": "unknown_action"]))
      }
    }
  }

  func reloadLastConfig() {
    workQueue.async { [weak self] in
      guard let self, let cfg = self.lastConfigJson else { return }
      try? self.commandServer?.startOrReloadService(cfg, options: LibboxOverrideOptions())
    }
  }

  private func setupLibbox() throws {
    guard let base = FetuAppGroup.containerURL,
          let working = FetuAppGroup.workingDirectory,
          let temp = FetuAppGroup.tempDirectory
    else {
      throw makeError(14, "App Group container unavailable")
    }
    let opts = LibboxSetupOptions()
    opts.basePath = base.path
    opts.workingPath = working.path
    opts.tempPath = temp.path
    opts.fixAndroidStack = false
    opts.oomKillerEnabled = true
    opts.oomKillerDisabled = false
    opts.oomMemoryLimit = 0
    opts.debug = false
    try LibboxSetup(opts)
  }

  private func enterBlackholeHold() {
    inKillSwitchHold = true
    killSwitchEnabled = true
    try? commandServer?.closeService()
    let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
    settings.mtu = 1400
    let ipv4 = NEIPv4Settings(addresses: ["172.19.0.1"], subnetMasks: ["255.255.255.252"])
    ipv4.includedRoutes = [NEIPv4Route.default()]
    settings.ipv4Settings = ipv4
    let ipv6 = NEIPv6Settings(addresses: ["fdfe:dcba:9876::1"], networkPrefixLengths: [126])
    ipv6.includedRoutes = [NEIPv6Route.default()]
    settings.ipv6Settings = ipv6
    settings.dnsSettings = NEDNSSettings(servers: ["127.0.0.1"])
    setTunnelNetworkSettings(settings) { _ in }
    FetuAppGroup.saveErrorState(code: "kill_switch_active")
  }

  private func startMemoryPressureWatcher() {
    stopMemoryPressureWatcher()
    let src = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: workQueue)
    src.setEventHandler { [weak self] in
      self?.commandServer?.resetNetwork()
    }
    src.resume()
    memoryPressureSource = src
  }

  private func stopMemoryPressureWatcher() {
    memoryPressureSource?.cancel()
    memoryPressureSource = nil
  }

  private func cleanupCore() {
    try? commandServer?.closeService()
    commandServer?.close()
    commandServer = nil
    bridge = nil
  }

  private func encodeReply(_ payload: [String: Any]) -> Data? {
    try? JSONSerialization.data(withJSONObject: payload)
  }

  private func makeError(_ code: Int, _ message: String) -> NSError {
    NSError(domain: "com.fetu.app", code: code, userInfo: [NSLocalizedDescriptionKey: message])
  }
}
