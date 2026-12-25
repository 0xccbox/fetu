#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "deep_link.h"
#include "desktop_apps.h"
#include "desktop_shell.h"
#include "power_monitor.h"
#include "subscription_files.h"
#include "tray_icon.h"
#include "win32_window.h"

// A window that hosts the Flutter view and desktop OS integration.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  FlutterWindow(const flutter::DartProject& project,
                UINT restore_message = 0,
                bool start_minimized = false,
                std::string initial_deep_link = std::string());
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void RestoreAndFocusWindow();
  void RequestQuit();
  void PerformQuit();
  void SaveBoundsSnapshot();

  // The project to run.
  flutter::DartProject project_;
  UINT restore_message_ = 0;
  bool start_minimized_ = false;
  // etu://… the process was started with: delivered once Dart is listening.
  std::string initial_deep_link_;
  bool start_maximized_ = false;
  bool was_maximized_ = false;
  bool restoring_bounds_ = false;
  bool quit_pending_ = false;
  bool quit_requested_ = false;
  RECT normal_bounds_ = {};

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Monitors WM_POWERBROADCAST sleep/wake events for VPN recovery.
  std::unique_ptr<PowerMonitor> power_monitor_;

  // System tray icon and desktop shell MethodChannel.
  std::unique_ptr<TrayIcon> tray_icon_;
  std::unique_ptr<DesktopShell> desktop_shell_;

  // Installed programs, running processes and icons for the Apps tab.
  std::unique_ptr<DesktopApps> desktop_apps_;

  // etu:// links from the browser (add a subscription, send to TV).
  std::unique_ptr<DeepLinkBridge> deep_link_;

  // Native file picker / saver for subscriptions and .fetu bundles.
  std::unique_ptr<SubscriptionFilesBridge> subscription_files_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
