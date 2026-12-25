#include "flutter_window.h"

#include <optional>
#include <string>
#include <utility>

#include "flutter/generated_plugin_registrant.h"
#include "single_instance.h"
#include "window_placement.h"

namespace {
constexpr UINT_PTR kQuitTimeoutTimerId = 1001;
constexpr UINT kQuitTimeoutMs = 1500;
constexpr UINT kPerformQuitMsg = WM_APP + 102;
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             UINT restore_message,
                             bool start_minimized,
                             std::string initial_deep_link)
    : project_(project),
      restore_message_(restore_message),
      start_minimized_(start_minimized),
      initial_deep_link_(std::move(initial_deep_link)) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  HWND hwnd = GetHandle();
  SingleInstanceGuard::TagMainWindow(hwnd);
  if (restore_message_ != 0) {
    ::ChangeWindowMessageFilterEx(hwnd, restore_message_, MSGFLT_ALLOW,
                                  nullptr);
  }

  bool restored = false;
  restoring_bounds_ = true;
  start_maximized_ = RestoreWindowBounds(hwnd, &normal_bounds_, &restored);
  restoring_bounds_ = false;
  was_maximized_ = start_maximized_;
  if (!restored) {
    ::GetWindowRect(hwnd, &normal_bounds_);
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  auto* messenger = flutter_controller_->engine()->messenger();
  power_monitor_ = std::make_unique<PowerMonitor>(messenger);
  tray_icon_ = std::make_unique<TrayIcon>(hwnd, [this](const char* action) {
    if (std::string(action) == "show") {
      RestoreAndFocusWindow();
    } else if (std::string(action) == "quit") {
      RequestQuit();
    } else if (desktop_shell_) {
      desktop_shell_->EmitTrayAction(action);
    }
  });
  tray_icon_->Create();

  DesktopShell::Callbacks shell_callbacks;
  shell_callbacks.on_update_tray = [this](const TrayIcon::State& state) {
    if (tray_icon_) {
      tray_icon_->UpdateState(state);
    }
  };
  shell_callbacks.on_show_window = [this]() { RestoreAndFocusWindow(); };
  shell_callbacks.on_confirm_quit = [this]() {
    HWND target = GetHandle();
    if (target != nullptr) {
      ::PostMessageW(target, kPerformQuitMsg, 0, 0);
    } else {
      PerformQuit();
    }
  };
  desktop_shell_ =
      std::make_unique<DesktopShell>(messenger, std::move(shell_callbacks));
  desktop_apps_ = std::make_unique<DesktopApps>(messenger);
  subscription_files_ =
      std::make_unique<SubscriptionFilesBridge>(messenger, hwnd);
  deep_link_ = std::make_unique<DeepLinkBridge>(messenger);
  if (!initial_deep_link_.empty()) {
    deep_link_->Deliver(initial_deep_link_);
    initial_deep_link_.clear();
  }

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([this]() {
    if (start_minimized_) {
      return;
    }
    if (start_maximized_) {
      ::ShowWindow(GetHandle(), SW_SHOWMAXIMIZED);
    } else {
      this->Show();
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  HWND hwnd = GetHandle();
  if (hwnd != nullptr) {
    ::KillTimer(hwnd, kQuitTimeoutTimerId);
    SaveBoundsSnapshot();
    SingleInstanceGuard::UntagMainWindow(hwnd);
  }
  if (desktop_shell_) {
    desktop_shell_->Dispose();
    desktop_shell_.reset();
  }
  if (desktop_apps_) {
    desktop_apps_->Dispose();
    desktop_apps_.reset();
  }
  if (subscription_files_) {
    subscription_files_->Dispose();
    subscription_files_.reset();
  }
  deep_link_.reset();
  if (tray_icon_) {
    tray_icon_->Destroy();
    tray_icon_.reset();
  }
  if (power_monitor_) {
    power_monitor_->Dispose();
    power_monitor_.reset();
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // A second launch (browser click on etu://…) hands its link to this window.
  if (message == WM_COPYDATA) {
    const std::string link = deep_link::LinkFromCopyData(
        reinterpret_cast<const COPYDATASTRUCT*>(lparam));
    if (!link.empty() && deep_link_) {
      deep_link_->Deliver(link);
      RestoreAndFocusWindow();
      return TRUE;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  if (message == kPerformQuitMsg) {
    PerformQuit();
    return 0;
  }

  if (message == kSubscriptionFilesDoneMsg && subscription_files_) {
    subscription_files_->DrainCompleted();
    return 0;
  }

  if (restore_message_ != 0 && message == restore_message_) {
    RestoreAndFocusWindow();
    return 0;
  }

  if (tray_icon_ && tray_icon_->HandleWindowMessage(message, wparam, lparam)) {
    return 0;
  }

  if (power_monitor_) {
    power_monitor_->HandleWindowMessage(message, wparam);
  }

  switch (message) {
    case WM_CLOSE:
      if (!quit_requested_ && tray_icon_ && tray_icon_->is_created()) {
        SaveBoundsSnapshot();
        ::ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;

    case WM_DPICHANGED: {
      if (restoring_bounds_) {
        return 0;
      }
      const LRESULT res =
          Win32Window::MessageHandler(hwnd, message, wparam, lparam);
      if (tray_icon_) {
        tray_icon_->ReloadIconForDpi();
      }
      return res;
    }

    case WM_EXITSIZEMOVE:
      SaveBoundsSnapshot();
      break;

    case WM_SIZE:
      if (::IsWindowVisible(hwnd) && !::IsIconic(hwnd)) {
        if (wparam == SIZE_MAXIMIZED) {
          was_maximized_ = true;
          SaveWindowBounds(normal_bounds_, true);
        } else if (wparam == SIZE_RESTORED) {
          was_maximized_ = false;
          RECT rc = {};
          if (CaptureNormalWindowRect(hwnd, &rc)) {
            normal_bounds_ = rc;
          }
        }
      }
      break;

    case WM_TIMER:
      if (wparam == kQuitTimeoutTimerId) {
        ::KillTimer(hwnd, kQuitTimeoutTimerId);
        PerformQuit();
        return 0;
      }
      break;

    case WM_ENDSESSION:
      if (wparam != 0) {
        PerformQuit();
        return 0;
      }
      break;

    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

void FlutterWindow::RestoreAndFocusWindow() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) {
    return;
  }
  const bool iconic = ::IsIconic(hwnd) != FALSE;
  const bool visible = ::IsWindowVisible(hwnd) != FALSE;
  if (!visible) {
    ::ShowWindow(hwnd, was_maximized_ ? SW_SHOWMAXIMIZED
                                      : (iconic ? SW_RESTORE : SW_SHOW));
  } else if (iconic) {
    ::ShowWindow(hwnd, was_maximized_ ? SW_SHOWMAXIMIZED : SW_RESTORE);
  }
  if (!::SetForegroundWindow(hwnd)) {
    HWND fg = ::GetForegroundWindow();
    const DWORD fg_thread =
        fg != nullptr ? ::GetWindowThreadProcessId(fg, nullptr) : 0;
    const DWORD cur_thread = ::GetCurrentThreadId();
    if (fg_thread != 0 && fg_thread != cur_thread &&
        ::AttachThreadInput(fg_thread, cur_thread, TRUE)) {
      ::SetForegroundWindow(hwnd);
      ::SetActiveWindow(hwnd);
      ::AttachThreadInput(fg_thread, cur_thread, FALSE);
    } else {
      ::SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
      ::SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_SHOWWINDOW);
      ::SetForegroundWindow(hwnd);
    }
  }
  ::BringWindowToTop(hwnd);
}

void FlutterWindow::RequestQuit() {
  if (quit_requested_ || quit_pending_) {
    return;
  }
  quit_pending_ = true;
  HWND hwnd = GetHandle();
  if (desktop_shell_ && hwnd != nullptr) {
    ::SetTimer(hwnd, kQuitTimeoutTimerId, kQuitTimeoutMs, nullptr);
    desktop_shell_->EmitTrayAction("quit");
  } else {
    PerformQuit();
  }
}

void FlutterWindow::PerformQuit() {
  if (quit_requested_) {
    return;
  }
  quit_pending_ = false;
  quit_requested_ = true;
  HWND hwnd = GetHandle();
  if (hwnd != nullptr) {
    ::KillTimer(hwnd, kQuitTimeoutTimerId);
  }
  SaveBoundsSnapshot();
  if (tray_icon_) {
    tray_icon_->Destroy();
  }
  Destroy();
}

void FlutterWindow::SaveBoundsSnapshot() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || !::IsWindow(hwnd)) {
    return;
  }
  RECT rc = {};
  if (CaptureNormalWindowRect(hwnd, &rc)) {
    normal_bounds_ = rc;
  }
  if (::IsWindowVisible(hwnd) && !::IsIconic(hwnd)) {
    was_maximized_ = ::IsZoomed(hwnd) != FALSE;
  }
  SaveWindowBounds(normal_bounds_, was_maximized_);
}
