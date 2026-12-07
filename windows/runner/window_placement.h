#ifndef RUNNER_WINDOW_PLACEMENT_H_
#define RUNNER_WINDOW_PLACEMENT_H_

#include <windows.h>

// Persists and restores window geometry (position, size, maximized flag) in
// HKCU\Software\Fetu\Window with monitor work-area validation.
void SaveWindowBounds(const RECT& normal_rect, bool is_maximized);

// Reads current normal window rect when visible and neither minimized nor
// maximized. Returns false if the window is currently maximized/minimized/hidden.
bool CaptureNormalWindowRect(HWND hwnd, RECT* out_rect);

// Restores saved window bounds in screen coordinates via SetWindowPos.
// Returns true if the window should be shown maximized.
bool RestoreWindowBounds(HWND hwnd, RECT* out_normal_rect, bool* restored);

#endif  // RUNNER_WINDOW_PLACEMENT_H_
