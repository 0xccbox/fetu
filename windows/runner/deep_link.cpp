#include "deep_link.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cctype>
#include <utility>

namespace deep_link {
namespace {

constexpr char kScheme[] = "fetu://";
constexpr wchar_t kClassKey[] = L"Software\\Classes\\fetu";
constexpr wchar_t kCommandKey[] = L"Software\\Classes\\fetu\\shell\\open\\command";

bool SetRegistryString(const wchar_t* subkey, const wchar_t* name,
                       const std::wstring& value) {
  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, subkey, 0, nullptr, 0,
                        KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS) {
    return false;
  }
  const LONG status = ::RegSetValueExW(
      key, name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value.c_str()),
      static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
  ::RegCloseKey(key);
  return status == ERROR_SUCCESS;
}

std::wstring ReadRegistryString(const wchar_t* subkey, const wchar_t* name) {
  HKEY key = nullptr;
  if (::RegOpenKeyExW(HKEY_CURRENT_USER, subkey, 0, KEY_QUERY_VALUE, &key) !=
      ERROR_SUCCESS) {
    return L"";
  }
  wchar_t buffer[2048] = {};
  DWORD size = sizeof(buffer) - sizeof(wchar_t);
  DWORD type = 0;
  const LONG status = ::RegQueryValueExW(
      key, name, nullptr, &type, reinterpret_cast<BYTE*>(buffer), &size);
  ::RegCloseKey(key);
  return (status == ERROR_SUCCESS && type == REG_SZ) ? std::wstring(buffer)
                                                     : L"";
}

}  // namespace

bool IsFetuLink(const std::string& value) {
  const size_t n = sizeof(kScheme) - 1;
  if (value.size() <= n) {
    return false;
  }
  for (size_t i = 0; i < n; ++i) {
    if (std::tolower(static_cast<unsigned char>(value[i])) != kScheme[i]) {
      return false;
    }
  }
  return true;
}

std::string FindLink(const std::vector<std::string>& arguments) {
  for (const auto& argument : arguments) {
    if (IsFetuLink(argument) && argument.size() <= kMaxLinkBytes) {
      return argument;
    }
  }
  return "";
}

std::string LinkFromCopyData(const COPYDATASTRUCT* data) {
  if (data == nullptr || data->dwData != kCopyDataMagic ||
      data->lpData == nullptr || data->cbData == 0 ||
      data->cbData > kMaxLinkBytes) {
    return "";
  }
  std::string link(static_cast<const char*>(data->lpData), data->cbData);
  // Пакет мог прийти с завершающим нулём.
  while (!link.empty() && link.back() == '\0') {
    link.pop_back();
  }
  return IsFetuLink(link) ? link : "";
}

void RegisterProtocolForCurrentUser() {
  wchar_t exe[MAX_PATH] = {};
  const DWORD length = ::GetModuleFileNameW(nullptr, exe, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    return;
  }
  const std::wstring command = L"\"" + std::wstring(exe) + L"\" \"%1\"";
  const std::wstring current = ReadRegistryString(kCommandKey, nullptr);
  if (current == command) {
    return;
  }
  // Запись, которая ведёт на другую программу, не перехватываем.
  if (!current.empty() &&
      current.find(L"fetu.exe") == std::wstring::npos) {
    return;
  }
  SetRegistryString(kClassKey, nullptr, L"URL:Fetu");
  SetRegistryString(kClassKey, L"URL Protocol", L"");
  SetRegistryString(kCommandKey, nullptr, command);
}

}  // namespace deep_link

namespace {
constexpr char kChannelName[] = "com.fetu.app/deep_link";
constexpr char kOnDeepLinkMethod[] = "onDeepLink";
constexpr char kConsumeMethod[] = "consumePendingDeepLink";
}  // namespace

DeepLinkBridge::DeepLinkBridge(flutter::BinaryMessenger* messenger) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kChannelName, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });
}

void DeepLinkBridge::Deliver(const std::string& link) {
  if (link.empty()) {
    return;
  }
  if (dart_ready_ && channel_) {
    channel_->InvokeMethod(kOnDeepLinkMethod,
                           std::make_unique<flutter::EncodableValue>(link));
  } else {
    pending_ = link;
  }
}

void DeepLinkBridge::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() == kConsumeMethod) {
    dart_ready_ = true;
    if (pending_.empty()) {
      result->Success();
    } else {
      std::string link = std::move(pending_);
      pending_.clear();
      result->Success(flutter::EncodableValue(link));
    }
    return;
  }
  result->NotImplemented();
}