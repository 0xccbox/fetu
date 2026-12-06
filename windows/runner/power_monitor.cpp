#include "power_monitor.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <utility>

namespace {
constexpr char kPowerChannelName[] = "com.fetu.app/desktop_power";
constexpr char kPowerEventMethod[] = "onPowerEvent";
}  // namespace

PowerMonitor::PowerMonitor(flutter::BinaryMessenger* messenger) {
  if (!messenger) {
    return;
  }
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kPowerChannelName,
      &flutter::StandardMethodCodec::GetInstance());
}

void PowerMonitor::HandleWindowMessage(UINT message, WPARAM wparam) {
  if (message != WM_POWERBROADCAST || !channel_) {
    return;
  }
  switch (wparam) {
    case PBT_APMSUSPEND:
      EmitEvent("suspend");
      break;
    case PBT_APMRESUMEAUTOMATIC:
    case PBT_APMRESUMESUSPEND:
      EmitEvent("resume");
      break;
    default:
      break;
  }
}

void PowerMonitor::Dispose() {
  channel_.reset();
}

void PowerMonitor::EmitEvent(const char* event_name) {
  if (!channel_) {
    return;
  }
  auto argument =
      std::make_unique<flutter::EncodableValue>(std::string(event_name));
  channel_->InvokeMethod(kPowerEventMethod, std::move(argument));
}
