#ifndef LINUX_DESKTOP_STATE_H_
#define LINUX_DESKTOP_STATE_H_

#include <gtk/gtk.h>

struct FetuWindowBounds {
  gint left = 0;
  gint top = 0;
  gint width = 960;
  gint height = 720;
  gboolean has_position = FALSE;
  gboolean maximized = FALSE;
};

// Loads saved window bounds from ~/.config/fetu/window_state.ini and clamps
// them to the nearest monitor work area.
FetuWindowBounds fetu_load_window_bounds();

// Saves normal window bounds and maximized flag to disk.
void fetu_save_window_bounds(const FetuWindowBounds& bounds);

// Checks or updates ~/.config/autostart/fetu.desktop.
bool fetu_is_autostart_enabled();
bool fetu_set_autostart_enabled(bool enabled);

#endif  // LINUX_DESKTOP_STATE_H_
