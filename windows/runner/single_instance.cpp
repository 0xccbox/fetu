#include "single_instance.h"

#include "deep_link.h"

namespace {

constexpr wchar_t kMutexName[] = L"Local\\com.fetu.app.SingleInstanceMutex";
constexpr wchar_t kRestoreMessageName[] = L"com.fetu.app.RestoreWindow";
constexpr wchar_t kWindowPropName[] = L"FetuMainWindow";
constexpr wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";
constexpr DWORD kFindWindowStepMs = 25;
constexpr int kFindWindowAttempts = 80;  // до 2 секунд ожидания создания HWND

struct EnumTarget {
  HWND found = nullptr;
};

BOOL CALLBACK FindTaggedWindowProc(HWND hwnd, LPARAM lparam) {
  if (::GetPropW(hwnd, kWindowPropName) != nullptr) {
    auto* target = reinterpret_cast<EnumTarget*>(lparam);
    target->found = hwnd;
    return FALSE;
  }
  return TRUE;
}

HWND FindPrimaryWindow() {
  EnumTarget target;
  ::EnumWindows(FindTaggedWindowProc, reinterpret_cast<LPARAM>(&target));
  if (target.found != nullptr) {
    return target.found;
  }
  return ::FindWindowW(kWindowClassName, L"Fetu");
}

}  // namespace

SingleInstanceGuard::SingleInstanceGuard()
    : restore_message_(::RegisterWindowMessageW(kRestoreMessageName)) {}

SingleInstanceGuard::~SingleInstanceGuard() {
  if (mutex_ != nullptr) {
    ::CloseHandle(mutex_);
    mutex_ = nullptr;
  }
}

bool SingleInstanceGuard::TryAcquire() {
  if (mutex_ != nullptr) {
    return true;
  }
  mutex_ = ::CreateMutexW(nullptr, FALSE, kMutexName);
  const DWORD err = ::GetLastError();
  if (mutex_ == nullptr) {
    return err != ERROR_ACCESS_DENIED;
  }
  if (err == ERROR_ALREADY_EXISTS) {
    ::CloseHandle(mutex_);
    mutex_ = nullptr;
    return false;
  }
  return true;
}

void SingleInstanceGuard::ActivateExistingWindow(
    const std::string& link) const {
  if (restore_message_ == 0) {
    return;
  }
  HWND hwnd = nullptr;
  for (int i = 0; i < kFindWindowAttempts; ++i) {
    hwnd = FindPrimaryWindow();
    if (hwnd != nullptr) {
      break;
    }
    ::Sleep(kFindWindowStepMs);
  }
  if (hwnd == nullptr) {
    return;
  }
  DWORD pid = 0;
  ::GetWindowThreadProcessId(hwnd, &pid);
  if (pid != 0) {
    ::AllowSetForegroundWindow(pid);
  }
  if (!link.empty()) {
    COPYDATASTRUCT data = {};
    data.dwData = deep_link::kCopyDataMagic;
    data.cbData = static_cast<DWORD>(link.size());
    data.lpData = const_cast<char*>(link.data());
    DWORD_PTR ignored = 0;
    ::SendMessageTimeoutW(hwnd, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data),
                          SMTO_ABORTIFHUNG, 3000, &ignored);
  }
  ::PostMessageW(hwnd, restore_message_, 0, 0);
}

void SingleInstanceGuard::TagMainWindow(HWND hwnd) {
  if (hwnd != nullptr) {
    ::SetPropW(hwnd, kWindowPropName, reinterpret_cast<HANDLE>(1));
  }
}

void SingleInstanceGuard::UntagMainWindow(HWND hwnd) {
  if (hwnd != nullptr) {
    ::RemovePropW(hwnd, kWindowPropName);
  }
}
