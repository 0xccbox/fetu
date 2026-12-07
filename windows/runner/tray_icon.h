#ifndef RUNNER_TRAY_ICON_H_
#define RUNNER_TRAY_ICON_H_

#include <windows.h>
#include <shellapi.h>

#include <functional>
#include <memory>
#include <string>

// Manages the Windows notification area (system tray) icon and context menu.
class TrayIcon {
 public:
  struct State {
    std::wstring status_label = L"Fetu";
    std::wstring show_label = L"Open Fetu";
    std::wstring toggle_label;
    std::wstring quit_label = L"Quit";
    bool can_toggle = false;
  };

  using ActionCallback = std::function<void(const char* action)>;

  TrayIcon(HWND hwnd, ActionCallback on_action);
  ~TrayIcon();

  TrayIcon(const TrayIcon&) = delete;
  TrayIcon& operator=(const TrayIcon&) = delete;

  bool Create();
  void Destroy();
  bool is_created() const { return created_; }
  void UpdateState(const State& state);
  void ReloadIconForDpi();

  // Handles tray icon callbacks and TaskbarCreated re-registration.
  // Returns true if |message| was consumed.
  bool HandleWindowMessage(UINT message, WPARAM wparam, LPARAM lparam);

 private:
  void LoadTrayIconHandle();
  void ReleaseIcon();
  void ShowContextMenu(const POINT* anchor);
  void ApplyTooltip();

  HWND hwnd_ = nullptr;
  ActionCallback on_action_;
  NOTIFYICONDATAW nid_ = {};
  UINT taskbar_created_msg_ = 0;
  bool created_ = false;
  bool v4_active_ = false;
  bool icon_owned_ = false;
  std::shared_ptr<bool> alive_ = std::make_shared<bool>(true);
  State state_;
};

#endif  // RUNNER_TRAY_ICON_H_
