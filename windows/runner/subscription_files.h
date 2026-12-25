#ifndef RUNNER_SUBSCRIPTION_FILES_H_
#define RUNNER_SUBSCRIPTION_FILES_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <atomic>
#include <functional>
#include <memory>
#include <mutex>
#include <queue>

// Window message posted from worker threads when a native open/save dialog closes.
constexpr UINT kSubscriptionFilesDoneMsg = WM_APP + 105;

// Native Win32 open/save dialogs for subscription text and .fetu bundles.
// Dialogs run on a worker thread so the Flutter platform thread never blocks
// (and quit timers / window teardown never re-enter modal message loops).
class SubscriptionFilesBridge {
 public:
  SubscriptionFilesBridge(flutter::BinaryMessenger* messenger, HWND hwnd);
  ~SubscriptionFilesBridge();

  SubscriptionFilesBridge(const SubscriptionFilesBridge&) = delete;
  SubscriptionFilesBridge& operator=(const SubscriptionFilesBridge&) = delete;

  // Delivers completed dialog results on the window/platform thread.
  void DrainCompleted();

  // Marks bridge destroyed and drops pending results before engine teardown.
  void Dispose();

 private:
  struct CompletedCall {
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result;
    std::function<void(flutter::MethodResult<flutter::EncodableValue>*)> deliver;
  };

  struct SharedState {
    std::atomic<bool> alive{true};
    std::atomic<bool> busy{false};
    HWND hwnd = nullptr;
    std::mutex mutex;
    std::queue<CompletedCall> completed;
  };

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void EnqueueResult(
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result,
      std::function<void(flutter::MethodResult<flutter::EncodableValue>*)> deliver);

  std::shared_ptr<SharedState> state_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_SUBSCRIPTION_FILES_H_
