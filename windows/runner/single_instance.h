#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

#include <windows.h>

#include <string>

// Ensures only one GUI instance of Fetu runs per user session so shared
// Hive storage cannot be opened concurrently by two processes.
class SingleInstanceGuard {
 public:
  SingleInstanceGuard();
  ~SingleInstanceGuard();

  SingleInstanceGuard(const SingleInstanceGuard&) = delete;
  SingleInstanceGuard& operator=(const SingleInstanceGuard&) = delete;

  // Attempts to acquire the session mutex. Returns false if another instance
  // is already running.
  bool TryAcquire();

  // Finds the primary window (including hidden-to-tray) and posts the restore
  // message to bring it to the foreground. A non-empty |link| (etu://…) is
  // handed to that window first, so a click on Open in Fetu in the browser
  // reaches the instance that is already running.
  void ActivateExistingWindow(const std::string& link = std::string()) const;

  // Marks |hwnd| as the primary Fetu window for reliable discovery.
  static void TagMainWindow(HWND hwnd);
  static void UntagMainWindow(HWND hwnd);

  UINT restore_message() const { return restore_message_; }

 private:
  HANDLE mutex_ = nullptr;
  UINT restore_message_ = 0;
};

#endif  // RUNNER_SINGLE_INSTANCE_H_
