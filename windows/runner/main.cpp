#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include <flutter_windows.h>

#include "flutter_window.h"
#include "single_instance.h"
#include "deep_link.h"
#include "utils.h"

namespace {

// Стартовый размер окна в логических пикселях — портретный мобильный формат,
// чтобы интерфейс и логика на Windows совпадали с Android/iOS.
constexpr unsigned int kInitialWidth = 430;
constexpr unsigned int kInitialHeight = 820;

// Share of the monitor work area the initial window may occupy.
constexpr double kMaxWorkAreaShare = 0.9;

// Fits the initial window into the primary monitor work area (taskbar
// excluded) and centers it. Both |size| and the returned origin are in
// logical pixels; Win32Window::Create scales them by the monitor DPI.
Win32Window::Point FitAndCenter(Win32Window::Size& size) {
  const POINT zero = {0, 0};
  HMONITOR monitor = MonitorFromPoint(zero, MONITOR_DEFAULTTOPRIMARY);
  const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;

  RECT work = {0, 0, 0, 0};
  if (!::SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0) ||
      work.right <= work.left || work.bottom <= work.top) {
    return Win32Window::Point(10, 10);
  }
  const double work_width = (work.right - work.left) / scale;
  const double work_height = (work.bottom - work.top) / scale;

  const double min_w = std::min<double>(360.0, work_width);
  const double min_h = std::min<double>(480.0, work_height);
  size.width = static_cast<unsigned int>(std::max<double>(
      min_w, std::min<double>(kInitialWidth, work_width * kMaxWorkAreaShare)));
  size.height = static_cast<unsigned int>(std::max<double>(
      min_h, std::min<double>(kInitialHeight, work_height * kMaxWorkAreaShare)));

  const double x = work.left / scale + (work_width - size.width) / 2;
  const double y = work.top / scale + (work_height - size.height) / 2;
  return Win32Window::Point(static_cast<unsigned int>(std::max(0.0, x)),
                            static_cast<unsigned int>(std::max(0.0, y)));
}

bool HasMinimizedFlag(const std::vector<std::string>& args) {
  for (const auto& arg : args) {
    if (arg == "--minimized" || arg == "--tray") {
      return true;
    }
  }
  return false;
}

class ScopedComApartment {
 public:
  ScopedComApartment()
      : initialized_(SUCCEEDED(
            ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) {}
  ~ScopedComApartment() {
    if (initialized_) {
      ::CoUninitialize();
    }
  }
  ScopedComApartment(const ScopedComApartment&) = delete;
  ScopedComApartment& operator=(const ScopedComApartment&) = delete;

 private:
  bool initialized_;
};

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (!::SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_DEFAULT_DIRS)) {
    return EXIT_FAILURE;
  }
  // Single-instance guard before starting Dart/Hive to avoid DB lock crashes.
  SingleInstanceGuard instance_guard;
  std::vector<std::string> command_line_arguments = GetCommandLineArguments();
  // A browser click on Open in Fetu starts us with a etu://… argument.
  const std::string deep_link_url = deep_link::FindLink(command_line_arguments);
  if (!instance_guard.TryAcquire()) {
    instance_guard.ActivateExistingWindow(deep_link_url);
    return EXIT_SUCCESS;
  }
  deep_link::RegisterProtocolForCurrentUser();

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ScopedComApartment com_guard;

  flutter::DartProject project(L"data");

  const bool start_minimized =
      !deep_link_url.empty() ? false :
      HasMinimizedFlag(command_line_arguments) ||
      show_command == SW_SHOWMINIMIZED ||
      show_command == SW_SHOWMINNOACTIVE ||
      show_command == SW_MINIMIZE;

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, instance_guard.restore_message(),
                       start_minimized, deep_link_url);
  Win32Window::Size size(kInitialWidth, kInitialHeight);
  Win32Window::Point origin = FitAndCenter(size);
  if (!window.Create(L"Fetu", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  return EXIT_SUCCESS;
}
