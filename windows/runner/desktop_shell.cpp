#include "desktop_shell.h"

#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <string>
#include <utility>
#include <variant>

#include "autostart_windows.h"

namespace {

constexpr char kChannelName[] = "com.fetu.app/desktop_shell";
constexpr char kOnTrayActionMethod[] = "onTrayAction";

std::wstring Utf16FromUtf8(const std::string& utf8) {
  if (utf8.empty()) {
    return L"";
  }
  const int needed = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  if (needed <= 0) {
    return L"";
  }
  std::wstring out(static_cast<size_t>(needed), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                        out.data(), needed);
  return out;
}

std::wstring ReadStringArg(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) {
    return L"";
  }
  if (const auto* value = std::get_if<std::string>(&it->second)) {
    return Utf16FromUtf8(*value);
  }
  return L"";
}

bool ReadBoolArg(const flutter::EncodableMap& map,
                 const char* key,
                 bool fallback) {
  const auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) {
    return fallback;
  }
  if (const auto* value = std::get_if<bool>(&it->second)) {
    return *value;
  }
  return fallback;
}

}  // namespace

DesktopShell::DesktopShell(flutter::BinaryMessenger* messenger,
                           Callbacks callbacks)
    : callbacks_(std::move(callbacks)) {
  if (messenger == nullptr) {
    return;
  }
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kChannelName, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });
}

void DesktopShell::EmitTrayAction(const char* action) {
  if (!channel_ || action == nullptr) {
    return;
  }
  channel_->InvokeMethod(
      kOnTrayActionMethod,
      std::make_unique<flutter::EncodableValue>(std::string(action)));
}

void DesktopShell::Dispose() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
}

void DesktopShell::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "updateTrayState") {
    if (const auto* map =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      TrayIcon::State state;
      state.status_label = ReadStringArg(*map, "statusLabel");
      if (state.status_label.empty()) {
        state.status_label = L"Fetu";
      }
      state.show_label = ReadStringArg(*map, "showLabel");
      if (state.show_label.empty()) {
        state.show_label = L"Open Fetu";
      }
      state.toggle_label = ReadStringArg(*map, "toggleLabel");
      state.quit_label = ReadStringArg(*map, "quitLabel");
      if (state.quit_label.empty()) {
        state.quit_label = L"Quit";
      }
      state.can_toggle = ReadBoolArg(*map, "canToggle", false);
      if (callbacks_.on_update_tray) {
        callbacks_.on_update_tray(state);
      }
    }
    result->Success();
    return;
  }
  if (method == "isAutostartEnabled") {
    result->Success(flutter::EncodableValue(IsWindowsAutostartEnabled()));
    return;
  }
  if (method == "setAutostartEnabled") {
    bool enabled = false;
    if (const auto* map =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      enabled = ReadBoolArg(*map, "enabled", false);
    }
    result->Success(
        flutter::EncodableValue(SetWindowsAutostartEnabled(enabled)));
    return;
  }
  if (method == "showWindow") {
    if (callbacks_.on_show_window) {
      callbacks_.on_show_window();
    }
    result->Success();
    return;
  }
  if (method == "confirmQuit") {
    result->Success();
    if (callbacks_.on_confirm_quit) {
      callbacks_.on_confirm_quit();
    }
    return;
  }
  result->NotImplemented();
}
