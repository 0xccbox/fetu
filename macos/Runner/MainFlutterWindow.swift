import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow, NSWindowDelegate {
  private static let frameDefaultsKey = "FetuMainWindowFrame"
  private static let maximizedDefaultsKey = "FetuMainWindowMaximized"
  var allowClose = false

  override func awakeFromNib() {
    if AppDelegate.hasRunningDuplicateInstance() {
      super.awakeFromNib()
      return
    }

    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.title = "Fetu"
    self.minSize = NSSize(width: 360, height: 480)
    self.delegate = self

    if let restoredFrame = MainFlutterWindow.loadClampedFrame() {
      self.setFrame(restoredFrame, display: true)
      if UserDefaults.standard.bool(forKey: MainFlutterWindow.maximizedDefaultsKey) {
        self.zoom(nil)
      }
    } else {
      let initial = MainFlutterWindow.defaultCenteredFrame()
      self.setFrame(initial, display: true)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)
    super.awakeFromNib()
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    saveCurrentFrame()
    if allowClose {
      return true
    }
    sender.orderOut(nil)
    return false
  }

  func windowDidEndLiveResize(_ notification: Notification) {
    saveCurrentFrame()
  }

  func windowWillClose(_ notification: Notification) {
    saveCurrentFrame()
  }

  func clampToCurrentScreens() {
    guard !isZoomed && !styleMask.contains(.fullScreen) else { return }
    let clamped = MainFlutterWindow.clampFrameToBestScreen(self.frame)
    if clamped != self.frame {
      self.setFrame(clamped, display: true)
    }
  }

  func saveCurrentFrame() {
    let isFullscreen = styleMask.contains(.fullScreen)
    let zoomed = isZoomed || isFullscreen
    UserDefaults.standard.set(zoomed, forKey: MainFlutterWindow.maximizedDefaultsKey)
    if !zoomed {
      UserDefaults.standard.set(
        NSStringFromRect(self.frame),
        forKey: MainFlutterWindow.frameDefaultsKey
      )
    }
  }

  private static func loadClampedFrame() -> NSRect? {
    guard let raw = UserDefaults.standard.string(forKey: frameDefaultsKey) else {
      return nil
    }
    let rect = NSRectFromString(raw)
    if rect.width < 360 || rect.height < 480 {
      return nil
    }
    return clampFrameToBestScreen(rect)
  }

  private static func clampFrameToBestScreen(_ input: NSRect) -> NSRect {
    var rect = input
    let bestScreen = NSScreen.screens.max(by: { lhs, rhs in
      let a = lhs.visibleFrame.intersection(rect)
      let b = rhs.visibleFrame.intersection(rect)
      let areaA = a.isNull ? 0 : (a.width * a.height)
      let areaB = b.isNull ? 0 : (b.width * b.height)
      return areaA < areaB
    }) ?? NSScreen.main

    if let visible = bestScreen?.visibleFrame {
      rect.size.width = min(max(360, rect.width), visible.width)
      rect.size.height = min(max(480, rect.height), visible.height)
      rect.origin.x = min(max(rect.origin.x, visible.minX), visible.maxX - rect.width)
      rect.origin.y = min(max(rect.origin.y, visible.minY), visible.maxY - rect.height)
    }
    return rect
  }

  private static func defaultCenteredFrame() -> NSRect {
    let targetW: CGFloat = 430
    let targetH: CGFloat = 820
    guard let visible = NSScreen.main?.visibleFrame else {
      return NSRect(x: 100, y: 100, width: targetW, height: targetH)
    }
    let minW = min(CGFloat(360), visible.width)
    let minH = min(CGFloat(480), visible.height)
    let w = max(minW, min(targetW, visible.width * 0.9))
    let h = max(minH, min(targetH, visible.height * 0.9))
    let x = visible.midX - w / 2
    let y = visible.midY - h / 2
    return NSRect(x: x, y: y, width: w, height: h)
  }
}
