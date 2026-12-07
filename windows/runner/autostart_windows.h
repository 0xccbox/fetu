#ifndef RUNNER_AUTOSTART_WINDOWS_H_
#define RUNNER_AUTOSTART_WINDOWS_H_

// Checks whether Fetu is registered in HKCU Run for automatic login startup.
bool IsWindowsAutostartEnabled();

// Registers or removes Fetu in HKCU\Software\Microsoft\Windows\CurrentVersion\Run.
bool SetWindowsAutostartEnabled(bool enabled);

#endif  // RUNNER_AUTOSTART_WINDOWS_H_
