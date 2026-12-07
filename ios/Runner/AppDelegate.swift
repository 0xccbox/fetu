import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var deepLinkChannel: FlutterMethodChannel?
  private var pendingDeepLink: String?
  private var deepLinkReady = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let url = launchOptions?[.url] as? URL,
       url.scheme?.lowercased() == "fetu" {
      pendingDeepLink = url.absoluteString
    }
    if let controller = window?.rootViewController as? FlutterViewController {
      VpnMethodChannel.register(with: controller.binaryMessenger)
      let channel = FlutterMethodChannel(
        name: "com.fetu.app/deep_link",
        binaryMessenger: controller.binaryMessenger
      )
      deepLinkChannel = channel
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "consumePendingDeepLink" {
          self.deepLinkReady = true
          let link = self.pendingDeepLink
          self.pendingDeepLink = nil
          result(link)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if url.scheme?.lowercased() == "fetu" {
      let raw = url.absoluteString
      if deepLinkReady {
        deepLinkChannel?.invokeMethod("onDeepLink", arguments: raw)
      } else {
        pendingDeepLink = raw
      }
      return true
    }
    return super.application(app, open: url, options: options)
  }
}
