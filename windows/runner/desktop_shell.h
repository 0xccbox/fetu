#ifndef RUNNER_DESKTOP_SHELL_H_
#define RUNNER_DESKTOP_SHELL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <functional>
#include <memory>

#include "tray_icon.h"

// Platform channel bridge `com.fetu.app/desktop_shell` for Windows tray,
// window visibility, autostart registration, and graceful exit.
class DesktopShell {
 public:
  struct Callbacks {
    std::function<void(const TrayIcon::State&)> on_update_tray;
    std::function<void()> on_show_window;
    std::function<void()> on_confirm_quit;
  };

  DesktopShell(flutter::BinaryMessenger* messenger, Callbacks callbacks);
  ~DesktopShell() = default;

  DesktopShell(const DesktopShell&) = delete;
  DesktopShell& operator=(const DesktopShell&) = delete;

  void EmitTrayAction(const char* action);
  void Dispose();

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  Callbacks callbacks_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_DESKTOP_SHELL_H_
