import Flutter
import Foundation
import Network
import NetworkExtension

/// Flutter MethodChannel для управления NEPacketTunnelProvider и телеметрии на iOS.
final class VpnMethodChannel: NSObject {
  private static let channelName = "com.fetu.app/method_channel"

  private let channel: FlutterMethodChannel
  private var statusObserver: NSObjectProtocol?
  private var metricsTimer: Timer?
  private var killSwitchEnabled = false
  private var cachedManager: NETunnelProviderManager?

  private init(messenger: FlutterBinaryMessenger) {
    self.channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler(handleCall)
    observeStatusChanges()
  }

  static func register(with messenger: FlutterBinaryMessenger) {
    _ = VpnMethodChannel(messenger: messenger)
  }

  deinit {
    metricsTimer?.cancel()
    if let statusObserver {
      NotificationCenter.default.removeObserver(statusObserver)
    }
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "isVpnAvailable":
      result(isExtensionBundled())

    case "requestVpnPermission":
      loadOrCreateManager { manager, error in
        if let error {
          result(FlutterError(code: "PERMISSION_ERROR", message: error.localizedDescription, details: nil))
          return
        }
        result(manager != nil)
      }

    case "connect":
      guard let config = args?["config"] as? String else {
        result(FlutterError(code: "INVALID_CONFIG", message: "Missing config", details: nil))
        return
      }
      if let ks = args?["killSwitch"] as? Bool {
        killSwitchEnabled = ks
      }
      connect(configJson: config, killSwitch: killSwitchEnabled, result: result)

    case "disconnect":
      disconnect(result: result)

    case "reloadConfig":
      guard let config = args?["config"] as? String else {
        result(FlutterError(code: "INVALID_CONFIG", message: "Missing config", details: nil))
        return
      }
      if let ks = args?["killSwitch"] as? Bool {
        killSwitchEnabled = ks
      }
      reloadConfig(configJson: config, killSwitch: killSwitchEnabled, result: result)

    case "getStatus":
      loadExistingManager { [weak self] manager in
        guard let self else { return }
        result(self.mapStatus(manager?.connection.status ?? .disconnected))
      }

    case "getMetrics":
      fetchMetrics { metrics in result(metrics) }

    case "setKillSwitch":
      let enabled = args?["enabled"] as? Bool ?? false
      killSwitchEnabled = enabled
      setKillSwitch(enabled, result: result)

    case "enterKillSwitchHold":
      sendProviderAction(["action": "holdKillSwitch"]) { [weak self] reply in
        let active = (reply?["killSwitchActive"] as? Bool) ?? false
        if active {
          self?.channel.invokeMethod("onError", arguments: "kill_switch_active")
          self?.channel.invokeMethod("onStatusChanged", arguments: "error")
        }
        result(active)
      }

    case "getLastError":
      result(FetuAppGroup.loadErrorState())

    case "probeTcpBypass":
      let host = args?["host"] as? String ?? ""
      let port = args?["port"] as? Int ?? 0
      let timeoutMs = args?["timeoutMs"] as? Int ?? 2000
      probeTcpDirect(host: host, port: port, timeoutMs: timeoutMs, result: result)

    case "isUnderlyingCaptivePortal":
      result(false)

    case "getPhysicalInternetState":
      // iOS не отдаёт приложению подтверждённый статус физической сети:
      // честный «не знаю», слои 1 и 3 остаются в силе.
      result(nil)

    case "updateNotificationSession":
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func isExtensionBundled() -> Bool {
    guard let pluginsURL = Bundle.main.builtInPlugInsURL else { return false }
    let items = (try? FileManager.default.contentsOfDirectory(atPath: pluginsURL.path)) ?? []
    return items.contains { $0.hasSuffix(".appex") }
  }

  private func connect(configJson: String, killSwitch: Bool, result: @escaping FlutterResult) {
    loadOrCreateManager { [weak self] manager, error in
      guard let self else { return }
      guard let manager, error == nil else {
        result(FlutterError(code: "START_FAILED", message: error?.localizedDescription ?? "VPN profile unavailable", details: nil))
        return
      }
      _ = FetuAppGroup.saveConfigToKeychain(configJson)
      manager.isEnabled = true
      if let proto = manager.protocolConfiguration as? NETunnelProviderProtocol {
        proto.includeAllNetworks = killSwitch
        manager.protocolConfiguration = proto
      }
      manager.saveToPreferences { saveError in
        if let saveError {
          result(FlutterError(code: "START_FAILED", message: saveError.localizedDescription, details: nil))
          return
        }
        manager.loadFromPreferences { loadError in
          if let loadError {
            result(FlutterError(code: "START_FAILED", message: loadError.localizedDescription, details: nil))
            return
          }
          if manager.connection.status == .connected || manager.connection.status == .reasserting {
            // Если PacketTunnel удерживается в blackhole-режиме, startVPNTunnel() не сработает —
            // переключаем его через живой reload поверх активного провайдера.
            self.reloadConfig(configJson: configJson, killSwitch: killSwitch, result: result)
            return
          }
          do {
            let options: [String: NSObject] = [
              "config": configJson as NSString,
              "killSwitch": NSNumber(value: killSwitch),
            ]
            try manager.connection.startVPNTunnel(options: options)
            self.startMetricsPolling()
            result(nil)
          } catch {
            result(FlutterError(code: "START_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  private func disconnect(result: @escaping FlutterResult) {
    stopMetricsPolling()
    FetuAppGroup.clearKeychainConfig()
    FetuAppGroup.saveErrorState(code: nil)
    loadExistingManager { manager in
      manager?.connection.stopVPNTunnel()
      result(nil)
    }
  }

  private func reloadConfig(configJson: String, killSwitch: Bool, result: @escaping FlutterResult) {
    _ = FetuAppGroup.saveConfigToKeychain(configJson)
    sendProviderAction(["action": "reload", "config": configJson, "killSwitch": killSwitch]) { reply in
      if (reply?["ok"] as? Bool) == true {
        result(nil)
      } else {
        let code = (reply?["error"] as? String) ?? "reload_failed"
        result(FlutterError(code: code.uppercased(), message: "iOS tunnel reload failed", details: nil))
      }
    }
  }

  private func setKillSwitch(_ enabled: Bool, result: @escaping FlutterResult) {
    loadOrCreateManager { [weak self] manager, error in
      guard let self, let manager, error == nil else {
        result(false)
        return
      }
      if let proto = manager.protocolConfiguration as? NETunnelProviderProtocol {
        proto.includeAllNetworks = enabled
        manager.protocolConfiguration = proto
      }
      manager.saveToPreferences { saveErr in
        if saveErr != nil {
          result(false)
          return
        }
        self.sendProviderAction(["action": "setKillSwitch", "enabled": enabled]) { _ in
          result(true)
        }
      }
    }
  }

  private func loadOrCreateManager(completion: @escaping (NETunnelProviderManager?, Error?) -> Void) {
    NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
      if let error {
        completion(nil, error)
        return
      }
      let manager = managers?.first ?? NETunnelProviderManager()
      let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
      proto.providerBundleIdentifier = FetuAppGroup.tunnelBundleIdentifier
      proto.serverAddress = "Fetu"
      proto.disconnectOnSleep = false
      proto.includeAllNetworks = self?.killSwitchEnabled ?? false
      manager.protocolConfiguration = proto
      manager.localizedDescription = "Fetu VPN"
      manager.isEnabled = true
      manager.saveToPreferences { saveError in
        if let saveError {
          completion(nil, saveError)
          return
        }
        manager.loadFromPreferences { loadError in
          self?.cachedManager = manager
          completion(loadError == nil ? manager : nil, loadError)
        }
      }
    }
  }

  private func loadExistingManager(completion: @escaping (NETunnelProviderManager?) -> Void) {
    if let cachedManager {
      completion(cachedManager)
      return
    }
    NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, _ in
      self?.cachedManager = managers?.first
      completion(managers?.first)
    }
  }

  private func observeStatusChanges() {
    statusObserver = NotificationCenter.default.addObserver(
      forName: .NEVPNStatusDidChange,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      guard let self,
            let conn = notification.object as? NEVPNConnection
      else { return }
      let status = self.mapStatus(conn.status)
      self.channel.invokeMethod("onStatusChanged", arguments: status)
      if conn.status == .connected {
        self.startMetricsPolling()
      } else if conn.status == .disconnected || conn.status == .invalid {
        self.stopMetricsPolling()
      }
    }
  }

  private func startMetricsPolling() {
    metricsTimer?.invalidate()
    metricsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
      self?.fetchMetrics { metrics in
        guard let metrics else { return }
        self?.channel.invokeMethod("onMetricsUpdated", arguments: metrics)
      }
    }
  }

  private func stopMetricsPolling() {
    metricsTimer?.invalidate()
    metricsTimer = nil
  }

  private func fetchMetrics(completion: @escaping ([String: Any]?) -> Void) {
    sendProviderAction(["action": "metrics"]) { reply in
      guard let reply, (reply["status"] as? String) == "connected" else {
        completion(nil)
        return
      }
      completion([
        "uploadBytes": reply["uploadBytes"] ?? 0,
        "downloadBytes": reply["downloadBytes"] ?? 0,
        "uploadSpeed": reply["uploadSpeed"] ?? 0,
        "downloadSpeed": reply["downloadSpeed"] ?? 0,
        "ping": reply["ping"] ?? 0,
      ])
    }
  }

  private func sendProviderAction(_ payload: [String: Any], completion: @escaping ([String: Any]?) -> Void) {
    loadExistingManager { manager in
      guard let session = manager?.connection as? NETunnelProviderSession,
            let data = try? JSONSerialization.data(withJSONObject: payload)
      else {
        completion(nil)
        return
      }
      do {
        try session.sendProviderMessage(data) { replyData in
          guard let replyData,
                let reply = try? JSONSerialization.jsonObject(with: replyData) as? [String: Any]
          else {
            completion(nil)
            return
          }
          completion(reply)
        }
      } catch {
        completion(nil)
      }
    }
  }

  private func probeTcpDirect(host: String, port: Int, timeoutMs: Int, result: @escaping FlutterResult) {
    guard !host.isEmpty, let nwPort = NWEndpoint.Port(rawValue: UInt16(clamping: port)) else {
      result(nil)
      return
    }
    let params = NWParameters.tcp
    params.prohibitedInterfaceTypes = [.other]
    let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: params)
    let lock = NSLock()
    var finished = false
    let finish: (Bool?) -> Void = { value in
      lock.lock()
      let already = finished
      finished = true
      lock.unlock()
      if !already {
        conn.cancel()
        DispatchQueue.main.async { result(value) }
      }
    }
    let queue = DispatchQueue(label: "com.fetu.app.probe")
    conn.stateUpdateHandler = { state in
      switch state {
      case .ready:
        finish(true)
      case .failed, .cancelled:
        finish(false)
      default:
        break
      }
    }
    conn.start(queue: queue)
    queue.asyncAfter(deadline: .now() + .milliseconds(max(200, timeoutMs))) {
      finish(false)
    }
  }

  private func mapStatus(_ status: NEVPNStatus) -> String {
    switch status {
    case .connecting, .reasserting:
      return "connecting"
    case .connected:
      if FetuAppGroup.loadErrorState() == "kill_switch_active" {
        return "error"
      }
      return "connected"
    case .disconnecting:
      return "disconnecting"
    case .disconnected, .invalid:
      return "disconnected"
    @unknown default:
      return "disconnected"
    }
  }
}
