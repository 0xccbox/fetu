#ifndef RUNNER_POWER_MONITOR_H_
#define RUNNER_POWER_MONITOR_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Отслеживает Win32-события сна и пробуждения (WM_POWERBROADCAST) и
// отправляет их в Flutter через MethodChannel `com.fetu.app/desktop_power`.
class PowerMonitor {
 public:
  explicit PowerMonitor(flutter::BinaryMessenger* messenger);
  ~PowerMonitor() = default;

  PowerMonitor(const PowerMonitor&) = delete;
  PowerMonitor& operator=(const PowerMonitor&) = delete;

  void HandleWindowMessage(UINT message, WPARAM wparam);
  void Dispose();

 private:
  void EmitEvent(const char* event_name);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_POWER_MONITOR_H_
