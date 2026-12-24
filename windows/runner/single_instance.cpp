#include "single_instance.h"

#include <array>

#include "deep_link.h"

namespace {

constexpr wchar_t kMutexName[] = L"Local\\com.fetu.app.SingleInstanceMutex";
constexpr wchar_t kRestoreMessageName[] = L"com.fetu.app.RestoreWindow";
constexpr wchar_t kWindowPropName[] = L"FetuMainWindow";
constexpr DWORD kFindWindowStepMs = 25;
constexpr int kFindWindowAttempts = 80;  // до 2 секунд ожидания создания HWND
constexpr size_t kMaxImagePath = 32768;

// The window tag supports discovery. Verify the owner before passing a link.
DWORD TrustedWindowPid(HWND hwnd) {
  DWORD pid = 0;
  if (::GetWindowThreadProcessId(hwnd, &pid) == 0) {
    return 0;
  }
  HANDLE process = ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (process == nullptr) {
    return 0;
  }
  std::array<wchar_t, kMaxImagePath> image_path;
  DWORD image_length = static_cast<DWORD>(image_path.size());
  const BOOL has_image =
      ::QueryFullProcessImageNameW(process, 0, image_path.data(), &image_length);
  ::CloseHandle(process);
  if (!has_image) {
    return 0;
  }
  std::array<wchar_t, kMaxImagePath> self_path;
  const DWORD self_length = ::GetModuleFileNameW(
      nullptr, self_path.data(), static_cast<DWORD>(self_path.size()));
  if (self_length == 0 || self_length >= self_path.size()) {
    return 0;
  }
  return ::CompareStringOrdinal(
             image_path.data(), static_cast<int>(image_length), self_path.data(),
             static_cast<int>(self_length), TRUE) == CSTR_EQUAL
             ? pid
             : 0;
}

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

BOOL CALLBACK FindTrustedWindowProc(HWND hwnd, LPARAM lparam) {
  if (::GetPropW(hwnd, kWindowPropName) != nullptr && TrustedWindowPid(hwnd) != 0) {
    auto* target = reinterpret_cast<EnumTarget*>(lparam);
    target->found = hwnd;
    return FALSE;
  }
  return TRUE;
}

HWND FindPrimaryWindow(bool requireSameExecutable) {
  EnumTarget target;
  ::EnumWindows(requireSameExecutable ? FindTrustedWindowProc
                                      : FindTaggedWindowProc,
                reinterpret_cast<LPARAM>(&target));
  return target.found;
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
  // Installed and freshly built Fetu share app data and one-instance mutex.
  // Restoring the existing window is safe across builds; only forwarding a
  // deep link requires the same executable path.
  const bool forwardLink = !link.empty();
  for (int i = 0; i < kFindWindowAttempts; ++i) {
    hwnd = FindPrimaryWindow(forwardLink);
    if (hwnd != nullptr) {
      break;
    }
    ::Sleep(kFindWindowStepMs);
  }
  if (hwnd == nullptr) {
    return;
  }
  DWORD pid = 0;
  if (forwardLink) {
    pid = TrustedWindowPid(hwnd);
  } else {
    ::GetWindowThreadProcessId(hwnd, &pid);
  }
  if (pid == 0) {
    return;
  }
  ::AllowSetForegroundWindow(pid);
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
