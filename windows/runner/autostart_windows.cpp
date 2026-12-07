#include "autostart_windows.h"

#include <windows.h>

#include <string>
#include <vector>

namespace {

constexpr wchar_t kRunKey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
constexpr wchar_t kStartupApprovedKey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run";
constexpr wchar_t kRunValueName[] = L"Fetu";

std::wstring GetCurrentExecutablePath() {
  std::wstring buffer(MAX_PATH, L'\0');
  for (;;) {
    const DWORD len = ::GetModuleFileNameW(
        nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    if (len == 0) {
      return L"";
    }
    if (len < buffer.size()) {
      buffer.resize(len);
      return buffer;
    }
    if (buffer.size() >= 32768) {
      return L"";
    }
    buffer.resize(buffer.size() * 2);
  }
}

bool HasNonWhitespace(const std::wstring& value) {
  for (wchar_t ch : value) {
    if (ch != L' ' && ch != L'\t' && ch != L'\r' && ch != L'\n' && ch != L'\0') {
      return true;
    }
  }
  return false;
}

bool IsDisabledByStartupApproved() {
  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kStartupApprovedKey, 0, KEY_READ,
                      &key) != ERROR_SUCCESS) {
    return false;
  }
  std::vector<BYTE> data(32, 0);
  DWORD size = static_cast<DWORD>(data.size());
  DWORD type = 0;
  const LSTATUS res = ::RegQueryValueExW(key, kRunValueName, nullptr, &type,
                                         data.data(), &size);
  ::RegCloseKey(key);
  if (res != ERROR_SUCCESS || type != REG_BINARY || size < 1) {
    return false;
  }
  // В Explorer\StartupApproved нечётный первый байт (например 0x03/0x01)
  // означает, что запись отключена пользователем в Диспетчере задач.
  return (data[0] & 0x01) != 0;
}

void ClearStartupApprovedDisablement() {
  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kStartupApprovedKey, 0, KEY_WRITE,
                      &key) != ERROR_SUCCESS) {
    return;
  }
  ::RegDeleteValueW(key, kRunValueName);
  ::RegCloseKey(key);
}

}  // namespace

bool IsWindowsAutostartEnabled() {
  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, kRunKey, 0, KEY_READ, &key) !=
      ERROR_SUCCESS) {
    return false;
  }
  DWORD size = 0;
  DWORD type = 0;
  LSTATUS res =
      ::RegQueryValueExW(key, kRunValueName, nullptr, &type, nullptr, &size);
  if (res != ERROR_SUCCESS || (type != REG_SZ && type != REG_EXPAND_SZ) ||
      size <= sizeof(wchar_t)) {
    ::RegCloseKey(key);
    return false;
  }

  std::wstring value(size / sizeof(wchar_t), L'\0');
  res = ::RegQueryValueExW(key, kRunValueName, nullptr, &type,
                           reinterpret_cast<LPBYTE>(value.data()), &size);
  ::RegCloseKey(key);
  if (res != ERROR_SUCCESS || !HasNonWhitespace(value)) {
    return false;
  }
  return !IsDisabledByStartupApproved();
}

bool SetWindowsAutostartEnabled(bool enabled) {
  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, kRunKey, 0, nullptr,
                        REG_OPTION_NON_VOLATILE, KEY_WRITE, nullptr, &key,
                        nullptr) != ERROR_SUCCESS) {
    return false;
  }

  LSTATUS res = ERROR_SUCCESS;
  if (enabled) {
    const std::wstring exe = GetCurrentExecutablePath();
    if (exe.empty()) {
      ::RegCloseKey(key);
      return false;
    }
    const std::wstring cmd = L"\"" + exe + L"\"";
    const DWORD bytes =
        static_cast<DWORD>((cmd.size() + 1) * sizeof(wchar_t));
    res = ::RegSetValueExW(key, kRunValueName, 0, REG_SZ,
                           reinterpret_cast<const BYTE*>(cmd.c_str()), bytes);
    if (res == ERROR_SUCCESS) {
      ClearStartupApprovedDisablement();
    }
  } else {
    res = ::RegDeleteValueW(key, kRunValueName);
    if (res == ERROR_FILE_NOT_FOUND) {
      res = ERROR_SUCCESS;
    }
  }
  ::RegCloseKey(key);
  return res == ERROR_SUCCESS;
}
