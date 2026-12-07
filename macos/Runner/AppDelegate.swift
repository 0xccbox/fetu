import Cocoa
import FlutterMacOS
import ServiceManagement

@main
class AppDelegate: FlutterAppDelegate {
  private static let shellChannelName = "com.fetu.app/desktop_shell"
  private static let restoreNotification = Notification.Name("com.fetu.app.RestoreWindow")

  private var shellChannel: FlutterMethodChannel?
  private var statusItem: NSStatusItem?
  private var quitRequested = false
  private var awaitingTerminateReply = false
  private var quitTimer: Timer?
  private var restoreObserver: NSObjectProtocol?

  private var statusLabel = "Fetu"
  private var showLabel = "Open Fetu"
  private var toggleLabel = ""
  private var quitLabel = "Quit"
  private var canToggle = false

  static func hasRunningDuplicateInstance() -> Bool {
    guard let bundleId = Bundle.main.bundleIdentifier else {
      return false
    }
    let currentPid = ProcessInfo.processInfo.processIdentifier
    return NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
      .contains { $0.processIdentifier != currentPid && !$0.isTerminated }
  }

  private static var shouldStartMinimized: Bool {
    CommandLine.arguments.contains { $0 == "--minimized" || $0 == "--tray" }
  }

  override func applicationWillFinishLaunching(_ notification: Notification) {
    if activateExistingAndTerminateIfDuplicate() {
      return
    }
    super.applicationWillFinishLaunching(notification)
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    setupStatusItem()
    registerRestoreObserver()
    if let controller = mainFlutterWindow?.contentViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: AppDelegate.shellChannelName,
        binaryMessenger: controller.engine.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(FlutterMethodNotImplemented)
          return
        }
        self.handleMethodCall(call, result: result)
      }
      shellChannel = channel
    }
    if AppDelegate.shouldStartMinimized && statusItem != nil {
      mainFlutterWindow?.orderOut(nil)
    }
    super.applicationDidFinishLaunching(notification)
  }

  override func applicationWillTerminate(_ notification: Notification) {
    if let observer = restoreObserver {
      DistributedNotificationCenter.default().removeObserver(observer)
      restoreObserver = nil
    }
    super.applicationWillTerminate(notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(
    _ sender: NSApplication,
    hasVisibleWindows flag: Bool
  ) -> Bool {
    showMainWindow()
    return true
  }

  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if quitRequested || shellChannel == nil {
      (mainFlutterWindow as? MainFlutterWindow)?.allowClose = true
      (mainFlutterWindow as? MainFlutterWindow)?.saveCurrentFrame()
      return .terminateNow
    }
    awaitingTerminateReply = true
    requestGracefulQuit()
    return .terminateLater
  }

  private func activateExistingAndTerminateIfDuplicate() -> Bool {
    guard let bundleId = Bundle.main.bundleIdentifier else {
      return false
    }
    let currentPid = ProcessInfo.processInfo.processIdentifier
    let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
      .filter { $0.processIdentifier != currentPid && !$0.isTerminated }
    if let existing = others.first {
      if !AppDelegate.shouldStartMinimized {
        DistributedNotificationCenter.default().postNotificationName(
          AppDelegate.restoreNotification,
          object: bundleId,
          userInfo: nil,
          deliverImmediately: true
        )
        if #available(macOS 14.0, *) {
          existing.activate()
        } else {
          existing.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        }
      }
      NSApp.terminate(nil)
      return true
    }
    return false
  }

  private func registerRestoreObserver() {
    guard let bundleId = Bundle.main.bundleIdentifier else { return }
    restoreObserver = DistributedNotificationCenter.default().addObserver(
      forName: AppDelegate.restoreNotification,
      object: bundleId,
      queue: .main
    ) { [weak self] _ in
      self?.showMainWindow()
    }
  }

  private func setupStatusItem() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = item.button {
      if #available(macOS 12.0, *),
         let symbol = NSImage(systemSymbolName: "shield.lefthalf.filled", accessibilityDescription: "Fetu") {
        symbol.isTemplate = true
        button.image = symbol
      } else if #available(macOS 11.0, *),
                let symbol = NSImage(systemSymbolName: "shield.lefthalf.fill", accessibilityDescription: "Fetu") {
        symbol.isTemplate = true
        button.image = symbol
      } else if let copy = NSApp.applicationIconImage?.copy() as? NSImage {
        copy.size = NSSize(width: 18, height: 18)
        button.image = copy
      }
      button.toolTip = statusLabel
    }
    statusItem = item
    rebuildTrayMenu()
  }

  private func rebuildTrayMenu() {
    let menu = NSMenu()
    let statusMenuItem = NSMenuItem(title: statusLabel, action: nil, keyEquivalent: "")
    statusMenuItem.isEnabled = false
    menu.addItem(statusMenuItem)
    menu.addItem(NSMenuItem.separator())

    let showItem = NSMenuItem(title: showLabel, action: #selector(onShowClicked), keyEquivalent: "")
    showItem.target = self
    menu.addItem(showItem)

    if canToggle && !toggleLabel.isEmpty {
      let toggleItem = NSMenuItem(title: toggleLabel, action: #selector(onToggleClicked), keyEquivalent: "")
      toggleItem.target = self
      menu.addItem(toggleItem)
    }

    menu.addItem(NSMenuItem.separator())
    let quitItem = NSMenuItem(title: quitLabel, action: #selector(onQuitClicked), keyEquivalent: "q")
    quitItem.target = self
    menu.addItem(quitItem)

    statusItem?.menu = menu
    statusItem?.button?.toolTip = statusLabel
  }

  @objc private func onShowClicked() {
    showMainWindow()
  }

  @objc private func onToggleClicked() {
    shellChannel?.invokeMethod("onTrayAction", arguments: "toggle")
  }

  @objc private func onQuitClicked() {
    requestGracefulQuit()
  }

  private func showMainWindow() {
    guard let window = mainFlutterWindow else { return }
    if window.isMiniaturized {
      window.deminiaturize(nil)
    }
    (window as? MainFlutterWindow)?.clampToCurrentScreens()
    window.makeKeyAndOrderFront(nil)
    if #available(macOS 14.0, *) {
      NSApp.activate()
    } else {
      NSApp.activate(ignoringOtherApps: true)
    }
  }

  private func requestGracefulQuit() {
    if quitRequested { return }
    if let channel = shellChannel {
      quitTimer?.invalidate()
      let timer = Timer(timeInterval: 1.5, repeats: false) { [weak self] _ in
        self?.performQuit()
      }
      RunLoop.main.add(timer, forMode: .common)
      quitTimer = timer
      channel.invokeMethod("onTrayAction", arguments: "quit") { [weak self] res in
        if (res as? FlutterError) != nil || (res as? NSObject) === FlutterMethodNotImplemented {
          self?.performQuit()
        }
      }
    } else {
      performQuit()
    }
  }

  private func performQuit() {
    if quitRequested { return }
    quitRequested = true
    quitTimer?.invalidate()
    quitTimer = nil
    (mainFlutterWindow as? MainFlutterWindow)?.allowClose = true
    (mainFlutterWindow as? MainFlutterWindow)?.saveCurrentFrame()
    if awaitingTerminateReply {
      awaitingTerminateReply = false
      NSApp.reply(toApplicationShouldTerminate: true)
    } else {
      NSApp.terminate(nil)
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "updateTrayState":
      if let s = args?["statusLabel"] as? String, !s.isEmpty { statusLabel = s }
      if let s = args?["showLabel"] as? String, !s.isEmpty { showLabel = s }
      toggleLabel = args?["toggleLabel"] as? String ?? ""
      if let s = args?["quitLabel"] as? String, !s.isEmpty { quitLabel = s }
      canToggle = args?["canToggle"] as? Bool ?? false
      rebuildTrayMenu()
      result(nil)
    case "isAutostartEnabled":
      result(isAutostartEnabled())
    case "setAutostartEnabled":
      let enabled = args?["enabled"] as? Bool ?? false
      result(setAutostartEnabled(enabled))
    case "showWindow":
      showMainWindow()
      result(nil)
    case "confirmQuit":
      result(nil)
      performQuit()
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func isAutostartEnabled() -> Bool {
    if #available(macOS 13.0, *) {
      return SMAppService.mainApp.status == .enabled
    }
    return false
  }

  private func setAutostartEnabled(_ enabled: Bool) -> Bool {
    if #available(macOS 13.0, *) {
      do {
        let current = SMAppService.mainApp.status
        if enabled {
          if current != .enabled {
            try SMAppService.mainApp.register()
          }
          if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
          }
          return SMAppService.mainApp.status == .enabled
        } else {
          if current != .notRegistered {
            try SMAppService.mainApp.unregister()
          }
          return true
        }
      } catch {
        return false
      }
    }
    return false
  }
}
