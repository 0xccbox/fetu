import Darwin
import Foundation
import Libbox
import Network
import NetworkExtension

/// Реализация платформенных колбэков sing-box (Libbox 1.14.x) для iOS NEPacketTunnelProvider.
final class ApplePlatformBridge: NSObject,
  LibboxPlatformInterfaceProtocol,
  LibboxCommandServerHandlerProtocol,
  LibboxLocalDNSTransportProtocol
{
  private weak var provider: PacketTunnelProvider?
  private let monitorLock = NSLock()
  private var pathMonitor: NWPathMonitor?
  private var defaultListener: LibboxInterfaceUpdateListenerProtocol?
  private var includeAllNetworksFlag: Bool

  init(provider: PacketTunnelProvider, killSwitchEnabled: Bool) {
    self.provider = provider
    self.includeAllNetworksFlag = killSwitchEnabled
    super.init()
  }

  func updateKillSwitch(_ enabled: Bool) {
    monitorLock.lock()
    includeAllNetworksFlag = enabled
    monitorLock.unlock()
  }

  // MARK: - LibboxPlatformInterfaceProtocol

  func localDNSTransport() -> LibboxLocalDNSTransportProtocol? {
    self
  }

  func usePlatformAutoDetectInterfaceControl() -> Bool {
    false
  }

  func autoDetectInterfaceControl(_ fd: Int32) throws {}

  func openTun(_ options: LibboxTunOptionsProtocol?, ret0_: UnsafeMutablePointer<Int32>?) throws {
    guard let provider, let options else {
      throw NSError(domain: "com.fetu.app", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing tunnel provider"])
    }
    let settings = buildTunnelSettings(from: options)
    let semaphore = DispatchSemaphore(value: 0)
    var applyError: Error?
    provider.setTunnelNetworkSettings(settings) { error in
      applyError = error
      semaphore.signal()
    }
    semaphore.wait()
    if let applyError {
      throw applyError
    }
    if let fd = resolveTunnelFD(provider: provider), fd >= 0 {
      ret0_?.pointee = fd
      return
    }
    throw NSError(domain: "com.fetu.app", code: 2, userInfo: [NSLocalizedDescriptionKey: "Unable to resolve utun file descriptor"])
  }

  func findConnectionOwner(
    _ ipProtocol: Int32,
    sourceAddress: String?,
    sourcePort: Int32,
    destinationAddress: String?,
    destinationPort: Int32
  ) throws -> LibboxConnectionOwner {
    throw NSError(domain: "com.fetu.app", code: 3, userInfo: [NSLocalizedDescriptionKey: "Unsupported on iOS sandbox"])
  }

  func startDefaultInterfaceMonitor(_ listener: LibboxInterfaceUpdateListenerProtocol?) throws {
    monitorLock.lock()
    defaultListener = listener
    pathMonitor?.cancel()
    let monitor = NWPathMonitor()
    pathMonitor = monitor
    monitorLock.unlock()

    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      self.monitorLock.lock()
      let targetListener = self.defaultListener
      self.monitorLock.unlock()
      guard let targetListener else { return }
      if let primary = path.availableInterfaces.first {
        targetListener.updateDefaultInterface(
          primary.name,
          interfaceIndex: Int32(primary.index),
          isExpensive: path.isExpensive,
          isConstrained: path.isConstrained
        )
      } else {
        targetListener.updateDefaultInterface("", interfaceIndex: -1, isExpensive: false, isConstrained: false)
      }
    }
    monitor.start(queue: DispatchQueue(label: "com.fetu.app.nwpath"))
  }

  func closeDefaultInterfaceMonitor(_ listener: LibboxInterfaceUpdateListenerProtocol?) throws {
    monitorLock.lock()
    pathMonitor?.cancel()
    pathMonitor = nil
    defaultListener = nil
    monitorLock.unlock()
  }

  func getInterfaces() throws -> LibboxNetworkInterfaceIteratorProtocol {
    throw NSError(domain: "com.fetu.app", code: 4, userInfo: [NSLocalizedDescriptionKey: "Handled via NWPathMonitor"])
  }

  func underNetworkExtension() -> Bool {
    true
  }

  func includeAllNetworks() -> Bool {
    monitorLock.lock()
    defer { monitorLock.unlock() }
    return includeAllNetworksFlag
  }

  func readWIFIState() -> LibboxWIFIState? {
    nil
  }

  func clearDNSCache() {}

  func send(_ notification: LibboxNotification?) throws {}

  func cancelNotification(_ identifier: String?, typeID: Int32) throws {}

  func startNeighborMonitor(_ listener: LibboxNeighborUpdateListenerProtocol?) throws {}

  func closeNeighborMonitor(_ listener: LibboxNeighborUpdateListenerProtocol?) throws {}

  func registerMyInterface(_ name: String?) {}

  func usePlatformShell() -> Bool { false }

  func checkPlatformShell() throws {}

  func openShellSession(
    _ user: LibboxPlatformUser?,
    command: String?,
    environ: LibboxStringIteratorProtocol?,
    term: String?,
    rows: Int32,
    cols: Int32
  ) throws -> LibboxShellSessionProtocol {
    throw NSError(domain: "com.fetu.app", code: 5, userInfo: [NSLocalizedDescriptionKey: "Shell unsupported on iOS"])
  }

  func lookupUser(_ username: String?) throws -> LibboxPlatformUser {
    throw NSError(domain: "com.fetu.app", code: 6, userInfo: [NSLocalizedDescriptionKey: "LookupUser unsupported on iOS"])
  }

  func lookupSFTPServer() throws -> String { "" }

  func readSystemSSHHostKey() throws -> String { "" }

  func tailscaleHostname() -> String { "" }

  func usePlatformBridge() -> Bool { false }

  func createBridge(_ options: LibboxBridgeOptions?) throws -> LibboxBridgeSessionProtocol {
    throw NSError(domain: "com.fetu.app", code: 7, userInfo: [NSLocalizedDescriptionKey: "Bridge unsupported on iOS"])
  }

  // MARK: - LibboxLocalDNSTransportProtocol

  func raw() -> Bool { false }

  func lookup(_ ctx: LibboxExchangeContext?, network: String?, domain: String?) throws {}

  func exchange(_ ctx: LibboxExchangeContext?, message: Data?) throws {}

  // MARK: - LibboxCommandServerHandlerProtocol

  func serviceStop() throws {
    provider?.cancelTunnelWithError(nil)
  }

  func serviceReload() throws {
    provider?.reloadLastConfig()
  }

  func getSystemProxyStatus() throws -> LibboxSystemProxyStatus {
    let status = LibboxSystemProxyStatus()
    status.available = false
    status.enabled = false
    return status
  }

  func setSystemProxyEnabled(_ enabled: Bool) throws {}

  func triggerNativeCrash() throws {}

  func writeDebugMessage(_ message: String?) {}

  func connectSSHAgent() throws -> Int32 { -1 }

  // MARK: - Helpers

  private func resolveTunnelFD(provider: NEPacketTunnelProvider) -> Int32? {
    if let fd = provider.packetFlow.value(forKeyPath: "socket.fileDescriptor") as? Int32, fd >= 0 {
      return fd
    }
    let fallback = LibboxGetTunnelFileDescriptor()
    return fallback >= 0 ? fallback : nil
  }

  private func buildTunnelSettings(from options: LibboxTunOptionsProtocol) -> NEPacketTunnelNetworkSettings {
    let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
    settings.mtu = NSNumber(value: options.getMTU())

    let v4 = collectPrefixes(options.getInet4Address())
    if !v4.addresses.isEmpty {
      let ipv4 = NEIPv4Settings(addresses: v4.addresses, subnetMasks: v4.masks)
      ipv4.includedRoutes = collectIPv4Routes(options.getInet4RouteAddress())
      ipv4.excludedRoutes = collectIPv4Routes(options.getInet4RouteExcludeAddress())
      settings.ipv4Settings = ipv4
    }

    let v6 = collectPrefixes(options.getInet6Address())
    if !v6.addresses.isEmpty {
      let ipv6 = NEIPv6Settings(addresses: v6.addresses, networkPrefixLengths: v6.lengths)
      ipv6.includedRoutes = collectIPv6Routes(options.getInet6RouteAddress())
      ipv6.excludedRoutes = collectIPv6Routes(options.getInet6RouteExcludeAddress())
      settings.ipv6Settings = ipv6
    }

    var dnsServers: [String] = []
    var err: NSError?
    if let it = options.getDNSServerAddress(&err) {
      while it.hasNext() {
        let addr = it.next()
        if !addr.isEmpty { dnsServers.append(addr) }
      }
    }
    if !dnsServers.isEmpty {
      let dns = NEDNSSettings(servers: dnsServers)
      dns.matchDomains = [""]
      settings.dnsSettings = dns
    }
    return settings
  }

  private func collectPrefixes(_ it: LibboxRoutePrefixIteratorProtocol?) -> (addresses: [String], masks: [String], lengths: [NSNumber]) {
    var addresses: [String] = []
    var masks: [String] = []
    var lengths: [NSNumber] = []
    guard let it else { return (addresses, masks, lengths) }
    while it.hasNext() {
      guard let p = it.next() else { continue }
      addresses.append(p.address())
      masks.append(p.mask())
      lengths.append(NSNumber(value: p.prefix()))
    }
    return (addresses, masks, lengths)
  }

  private func collectIPv4Routes(_ it: LibboxRoutePrefixIteratorProtocol?) -> [NEIPv4Route] {
    var routes: [NEIPv4Route] = []
    guard let it else { return routes }
    while it.hasNext() {
      guard let p = it.next() else { continue }
      routes.append(NEIPv4Route(destinationAddress: p.address(), subnetMask: p.mask()))
    }
    return routes
  }

  private func collectIPv6Routes(_ it: LibboxRoutePrefixIteratorProtocol?) -> [NEIPv6Route] {
    var routes: [NEIPv6Route] = []
    guard let it else { return routes }
    while it.hasNext() {
      guard let p = it.next() else { continue }
      routes.append(NEIPv6Route(destinationAddress: p.address(), networkPrefixLength: NSNumber(value: p.prefix())))
    }
    return routes
  }
}
