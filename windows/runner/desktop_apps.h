#ifndef RUNNER_DESKTOP_APPS_H_
#define RUNNER_DESKTOP_APPS_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <cstdint>
#include <map>
#include <memory>
#include <string>
#include <vector>

// Platform channel bridge `com.fetu.app/desktop_apps`: installed programs,
// running processes, and PNG icons for the desktop Apps routing tab.
class DesktopApps {
 public:
  explicit DesktopApps(flutter::BinaryMessenger* messenger);
  ~DesktopApps() = default;

  DesktopApps(const DesktopApps&) = delete;
  DesktopApps& operator=(const DesktopApps&) = delete;

  void Dispose();

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::vector<uint8_t> LoadProgramIcon(const std::wstring& key);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::map<std::wstring, std::vector<uint8_t>> icon_cache_;
};

#endif  // RUNNER_DESKTOP_APPS_H_
