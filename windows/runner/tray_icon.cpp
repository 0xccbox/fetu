#include "tray_icon.h"

#include <flutter_windows.h>

#include <algorithm>
#include <cwchar>
#include <utility>

#include "resource.h"

namespace {

constexpr UINT kTrayIconId = 1;
constexpr UINT kTrayCallbackMsg = WM_APP + 101;
constexpr UINT kMenuCmdStatus = 2001;
constexpr UINT kMenuCmdShow = 2002;
constexpr UINT kMenuCmdToggle = 2003;
constexpr UINT kMenuCmdQuit = 2004;

void CopyTip(wchar_t* dest, size_t capacity, const std::wstring& text) {
  if (capacity == 0) {
    return;
  }
  const size_t count = std::min(text.size(), capacity - 1);
  if (count > 0) {
    wmemcpy(dest, text.data(), count);
  }
  dest[count] = L'\0';
}

std::wstring EscapeMenuMnemonics(const std::wstring& input) {
  std::wstring out;
  out.reserve(input.size() + 4);
  for (wchar_t ch : input) {
    if (ch == L'&') {
      out.push_back(L'&');
    }
    out.push_back(ch);
  }
  return out;
}

}  // namespace

TrayIcon::TrayIcon(HWND hwnd, ActionCallback on_action)
    : hwnd_(hwnd),
      on_action_(std::move(on_action)),
      taskbar_created_msg_(::RegisterWindowMessageW(L"TaskbarCreated")) {}

TrayIcon::~TrayIcon() {
  Destroy();
}

void TrayIcon::LoadTrayIconHandle() {
  ReleaseIcon();
  const UINT dpi =
      hwnd_ != nullptr ? FlutterDesktopGetDpiForHWND(hwnd_) : 96;
  const int icon_size =
      std::max<int>(16, ::MulDiv(16, static_cast<int>(dpi), 96));
  HICON custom = static_cast<HICON>(::LoadImageW(
      ::GetModuleHandleW(nullptr), MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
      icon_size, icon_size, LR_DEFAULTCOLOR));
  if (custom != nullptr) {
    nid_.hIcon = custom;
    icon_owned_ = true;
    return;
  }
  nid_.hIcon = ::LoadIconW(::GetModuleHandleW(nullptr),
                           MAKEINTRESOURCEW(IDI_APP_ICON));
  icon_owned_ = false;
}

void TrayIcon::ReleaseIcon() {
  if (icon_owned_ && nid_.hIcon != nullptr) {
    ::DestroyIcon(nid_.hIcon);
  }
  nid_.hIcon = nullptr;
  icon_owned_ = false;
}

bool TrayIcon::Create() {
  if (created_ || hwnd_ == nullptr) {
    return created_;
  }
  if (taskbar_created_msg_ != 0) {
    ::ChangeWindowMessageFilterEx(hwnd_, taskbar_created_msg_, MSGFLT_ALLOW,
                                  nullptr);
  }
  ReleaseIcon();
  nid_ = {};
  nid_.cbSize = sizeof(NOTIFYICONDATAW);
  nid_.hWnd = hwnd_;
  nid_.uID = kTrayIconId;
  nid_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid_.uCallbackMessage = kTrayCallbackMsg;
  LoadTrayIconHandle();
  CopyTip(nid_.szTip, sizeof(nid_.szTip) / sizeof(nid_.szTip[0]),
          state_.status_label);

  created_ = ::Shell_NotifyIconW(NIM_ADD, &nid_) != FALSE;
  if (created_) {
    nid_.uVersion = NOTIFYICON_VERSION_4;
    v4_active_ = ::Shell_NotifyIconW(NIM_SETVERSION, &nid_) != FALSE;
  } else {
    v4_active_ = false;
    ReleaseIcon();
  }
  return created_;
}

void TrayIcon::Destroy() {
  *alive_ = false;
  ::EndMenu();
  if (created_) {
    ::Shell_NotifyIconW(NIM_DELETE, &nid_);
    created_ = false;
  }
  v4_active_ = false;
  ReleaseIcon();
}

void TrayIcon::ReloadIconForDpi() {
  if (!created_ || hwnd_ == nullptr) {
    return;
  }
  LoadTrayIconHandle();
  if (nid_.hIcon == nullptr) {
    return;
  }
  nid_.uFlags = NIF_ICON;
  ::Shell_NotifyIconW(NIM_MODIFY, &nid_);
}

void TrayIcon::UpdateState(const State& state) {
  state_ = state;
  ApplyTooltip();
}

void TrayIcon::ApplyTooltip() {
  if (!created_) {
    return;
  }
  CopyTip(nid_.szTip, sizeof(nid_.szTip) / sizeof(nid_.szTip[0]),
          state_.status_label);
  nid_.uFlags = NIF_TIP;
  ::Shell_NotifyIconW(NIM_MODIFY, &nid_);
}

bool TrayIcon::HandleWindowMessage(UINT message,
                                   WPARAM wparam,
                                   LPARAM lparam) {
  if (taskbar_created_msg_ != 0 && message == taskbar_created_msg_) {
    created_ = false;
    v4_active_ = false;
    ReleaseIcon();
    Create();
    return false;
  }
  if (message != kTrayCallbackMsg) {
    return false;
  }
  const UINT event_id = v4_active_ ? LOWORD(lparam) : static_cast<UINT>(lparam);
  switch (event_id) {
    case NIN_SELECT:
    case NIN_KEYSELECT:
      if (on_action_) {
        on_action_("show");
      }
      return true;
    case WM_LBUTTONUP:
    case WM_LBUTTONDBLCLK:
      if (!v4_active_ && on_action_) {
        on_action_("show");
      }
      return !v4_active_;
    case WM_CONTEXTMENU: {
      POINT anchor = {};
      if (v4_active_) {
        anchor.x = static_cast<int>(static_cast<SHORT>(LOWORD(wparam)));
        anchor.y = static_cast<int>(static_cast<SHORT>(HIWORD(wparam)));
        const bool valid =
            ::MonitorFromPoint(anchor, MONITOR_DEFAULTTONULL) != nullptr;
        ShowContextMenu(valid ? &anchor : nullptr);
      } else {
        ShowContextMenu(nullptr);
      }
      return true;
    }
    case WM_RBUTTONUP:
      if (!v4_active_) {
        ShowContextMenu(nullptr);
        return true;
      }
      return false;
    default:
      return false;
  }
}

void TrayIcon::ShowContextMenu(const POINT* anchor) {
  if (hwnd_ == nullptr) {
    return;
  }
  HMENU menu = ::CreatePopupMenu();
  if (menu == nullptr) {
    return;
  }

  const std::wstring status = EscapeMenuMnemonics(state_.status_label);
  const std::wstring show = EscapeMenuMnemonics(state_.show_label);
  const std::wstring toggle = EscapeMenuMnemonics(state_.toggle_label);
  const std::wstring quit = EscapeMenuMnemonics(state_.quit_label);

  ::AppendMenuW(menu, MF_STRING | MF_DISABLED | MF_GRAYED, kMenuCmdStatus,
                status.c_str());
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kMenuCmdShow, show.c_str());
  if (state_.can_toggle && !toggle.empty()) {
    ::AppendMenuW(menu, MF_STRING, kMenuCmdToggle, toggle.c_str());
  }
  ::AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  ::AppendMenuW(menu, MF_STRING, kMenuCmdQuit, quit.c_str());

  POINT pt = {};
  if (anchor != nullptr) {
    pt = *anchor;
  } else {
    ::GetCursorPos(&pt);
  }

  const auto alive = alive_;
  HWND hwnd = hwnd_;
  ::SetForegroundWindow(hwnd);
  const UINT cmd = static_cast<UINT>(::TrackPopupMenu(
      menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd,
      nullptr));
  ::DestroyMenu(menu);

  if (!*alive) {
    return;
  }
  ::PostMessageW(hwnd, WM_NULL, 0, 0);

  if (!on_action_) {
    return;
  }
  switch (cmd) {
    case kMenuCmdShow:
      on_action_("show");
      break;
    case kMenuCmdToggle:
      on_action_("toggle");
      break;
    case kMenuCmdQuit:
      on_action_("quit");
      break;
    default:
      break;
  }
}
