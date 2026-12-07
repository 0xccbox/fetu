#include "window_placement.h"

#include <flutter_windows.h>

#include <algorithm>
#include <cstdint>

namespace {

constexpr wchar_t kRegSubkey[] = L"Software\\Fetu\\Window";
constexpr wchar_t kValLeft[] = L"Left";
constexpr wchar_t kValTop[] = L"Top";
constexpr wchar_t kValWidth[] = L"Width";
constexpr wchar_t kValHeight[] = L"Height";
constexpr wchar_t kValMaximized[] = L"Maximized";

constexpr int kMinLogicalWidth = 360;
constexpr int kMinLogicalHeight = 480;

bool ReadDword(HKEY key, const wchar_t* name, int32_t& out) {
  DWORD data = 0;
  DWORD size = sizeof(data);
  DWORD type = 0;
  if (::RegQueryValueExW(key, name, nullptr, &type,
                         reinterpret_cast<LPBYTE>(&data), &size) !=
          ERROR_SUCCESS ||
      type != REG_DWORD || size != sizeof(DWORD)) {
    return false;
  }
  out = static_cast<int32_t>(data);
  return true;
}

void WriteDword(HKEY key, const wchar_t* name, int32_t value) {
  const DWORD data = static_cast<DWORD>(value);
  ::RegSetValueExW(key, name, 0, REG_DWORD, reinterpret_cast<const BYTE*>(&data),
                   sizeof(data));
}

}  // namespace

bool CaptureNormalWindowRect(HWND hwnd, RECT* out_rect) {
  if (hwnd == nullptr || out_rect == nullptr || !::IsWindow(hwnd)) {
    return false;
  }
  if (!::IsWindowVisible(hwnd) || ::IsIconic(hwnd) || ::IsZoomed(hwnd)) {
    return false;
  }
  RECT rc = {};
  if (!::GetWindowRect(hwnd, &rc)) {
    return false;
  }
  if (rc.right <= rc.left || rc.bottom <= rc.top) {
    return false;
  }
  *out_rect = rc;
  return true;
}

void SaveWindowBounds(const RECT& normal_rect, bool is_maximized) {
  const int32_t width = normal_rect.right - normal_rect.left;
  const int32_t height = normal_rect.bottom - normal_rect.top;
  if (width <= 0 || height <= 0) {
    return;
  }

  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, kRegSubkey, 0, nullptr,
                        REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr, &key,
                        nullptr) != ERROR_SUCCESS) {
    return;
  }
  WriteDword(key, kValLeft, normal_rect.left);
  WriteDword(key, kValTop, normal_rect.top);
  WriteDword(key, kValWidth, width);
  WriteDword(key, kValHeight, height);
  WriteDword(key, kValMaximized, is_maximized ? 1 : 0);
  ::RegCloseKey(key);
}

bool RestoreWindowBounds(HWND hwnd, RECT* out_normal_rect, bool* restored) {
  if (restored != nullptr) {
    *restored = false;
  }
  if (hwnd == nullptr) {
    return false;
  }

  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kRegSubkey, 0, KEY_READ, &key) !=
      ERROR_SUCCESS) {
    return false;
  }

  int32_t left = 0;
  int32_t top = 0;
  int32_t width = 0;
  int32_t height = 0;
  int32_t maximized = 0;
  const bool ok = ReadDword(key, kValLeft, left) &&
                  ReadDword(key, kValTop, top) &&
                  ReadDword(key, kValWidth, width) &&
                  ReadDword(key, kValHeight, height);
  ReadDword(key, kValMaximized, maximized);
  ::RegCloseKey(key);

  if (!ok || width <= 0 || height <= 0) {
    return false;
  }

  RECT saved = {left, top, left + width, top + height};
  HMONITOR monitor = ::MonitorFromRect(&saved, MONITOR_DEFAULTTONEAREST);
  MONITORINFO mi = {};
  mi.cbSize = sizeof(mi);
  if (!::GetMonitorInfoW(monitor, &mi)) {
    return false;
  }

  const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
  const int min_w = static_cast<int>(kMinLogicalWidth * scale);
  const int min_h = static_cast<int>(kMinLogicalHeight * scale);
  const RECT& work = mi.rcWork;
  const int work_w = std::max<int>(1, work.right - work.left);
  const int work_h = std::max<int>(1, work.bottom - work.top);

  const int effective_min_w = std::min<int>(min_w, work_w);
  const int effective_min_h = std::min<int>(min_h, work_h);
  const int clamped_w = std::clamp<int>(width, effective_min_w, work_w);
  const int clamped_h = std::clamp<int>(height, effective_min_h, work_h);
  const int max_left = std::max<int>(work.left, work.right - clamped_w);
  const int max_top = std::max<int>(work.top, work.bottom - clamped_h);
  const int clamped_x = std::clamp<int>(left, work.left, max_left);
  const int clamped_y = std::clamp<int>(top, work.top, max_top);

  if (!::SetWindowPos(hwnd, nullptr, clamped_x, clamped_y, clamped_w, clamped_h,
                      SWP_NOZORDER | SWP_NOACTIVATE)) {
    return false;
  }

  if (out_normal_rect != nullptr) {
    *out_normal_rect = {clamped_x, clamped_y, clamped_x + clamped_w,
                        clamped_y + clamped_h};
  }
  if (restored != nullptr) {
    *restored = true;
  }
  return maximized != 0;
}
