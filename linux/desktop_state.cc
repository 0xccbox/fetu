#include "desktop_state.h"

#include <glib/gstdio.h>
#include <unistd.h>

#include <algorithm>
#include <string>

namespace {

constexpr gint kDefaultWidth = 960;
constexpr gint kDefaultHeight = 720;
constexpr gint kMinWidth = 360;
constexpr gint kMinHeight = 480;

gchar* WindowStatePath() {
  return g_build_filename(g_get_user_config_dir(), "fetu", "window_state.ini",
                          nullptr);
}

gchar* AutostartDirPath() {
  return g_build_filename(g_get_user_config_dir(), "autostart", nullptr);
}

gchar* AutostartDesktopPath() {
  return g_build_filename(g_get_user_config_dir(), "autostart", "fetu.desktop",
                          nullptr);
}

bool EnsureParentDir(const gchar* file_path) {
  g_autofree gchar* dir = g_path_get_dirname(file_path);
  return g_mkdir_with_parents(dir, 0700) == 0;
}

std::string ResolveExecutablePath() {
  g_autoptr(GError) error = nullptr;
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", &error);
  if (exe == nullptr || exe[0] == '\0') {
    return "";
  }
  return std::string(exe);
}

void ClampToMonitor(FetuWindowBounds& bounds) {
  GdkDisplay* display = gdk_display_get_default();
  if (display == nullptr) {
    return;
  }
  GdkMonitor* monitor = nullptr;
  if (bounds.has_position) {
    monitor = gdk_display_get_monitor_at_point(
        display, bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);
  }
  if (monitor == nullptr) {
    monitor = gdk_display_get_primary_monitor(display);
  }
  if (monitor == nullptr && gdk_display_get_n_monitors(display) > 0) {
    monitor = gdk_display_get_monitor(display, 0);
  }
  if (monitor == nullptr) {
    return;
  }
  GdkRectangle work = {};
  gdk_monitor_get_workarea(monitor, &work);
  if (work.width <= 0 || work.height <= 0) {
    return;
  }

  const gint max_w = std::max(kMinWidth, work.width);
  const gint max_h = std::max(kMinHeight, work.height);
  bounds.width = std::max(kMinWidth, std::min(bounds.width, max_w));
  bounds.height = std::max(kMinHeight, std::min(bounds.height, max_h));
  if (bounds.has_position) {
    const gint max_x = std::max(work.x, work.x + work.width - bounds.width);
    const gint max_y = std::max(work.y, work.y + work.height - bounds.height);
    bounds.left = std::max(work.x, std::min(bounds.left, max_x));
    bounds.top = std::max(work.y, std::min(bounds.top, max_y));
  }
}

}  // namespace

FetuWindowBounds fetu_load_window_bounds() {
  FetuWindowBounds bounds;
  bounds.width = kDefaultWidth;
  bounds.height = kDefaultHeight;

  g_autofree gchar* path = WindowStatePath();
  g_autoptr(GKeyFile) key_file = g_key_file_new();
  if (g_key_file_load_from_file(key_file, path, G_KEY_FILE_NONE, nullptr)) {
    const gint w = g_key_file_get_integer(key_file, "Window", "Width", nullptr);
    const gint h =
        g_key_file_get_integer(key_file, "Window", "Height", nullptr);
    if (w >= kMinWidth && h >= kMinHeight) {
      bounds.width = w;
      bounds.height = h;
    }
    if (g_key_file_has_key(key_file, "Window", "Left", nullptr) &&
        g_key_file_has_key(key_file, "Window", "Top", nullptr)) {
      bounds.left = g_key_file_get_integer(key_file, "Window", "Left", nullptr);
      bounds.top = g_key_file_get_integer(key_file, "Window", "Top", nullptr);
      bounds.has_position = TRUE;
    }
    bounds.maximized =
        g_key_file_get_boolean(key_file, "Window", "Maximized", nullptr);
  }
  ClampToMonitor(bounds);
  return bounds;
}

void fetu_save_window_bounds(const FetuWindowBounds& bounds) {
  if (bounds.width < kMinWidth || bounds.height < kMinHeight) {
    return;
  }
  g_autofree gchar* path = WindowStatePath();
  if (!EnsureParentDir(path)) {
    return;
  }
  g_autoptr(GKeyFile) key_file = g_key_file_new();
  g_key_file_set_integer(key_file, "Window", "Left", bounds.left);
  g_key_file_set_integer(key_file, "Window", "Top", bounds.top);
  g_key_file_set_integer(key_file, "Window", "Width", bounds.width);
  g_key_file_set_integer(key_file, "Window", "Height", bounds.height);
  g_key_file_set_boolean(key_file, "Window", "Maximized", bounds.maximized);
  g_key_file_save_to_file(key_file, path, nullptr);
}

bool fetu_is_autostart_enabled() {
  g_autofree gchar* path = AutostartDesktopPath();
  if (!g_file_test(path, G_FILE_TEST_IS_REGULAR)) {
    return false;
  }
  g_autoptr(GKeyFile) key_file = g_key_file_new();
  if (!g_key_file_load_from_file(key_file, path, G_KEY_FILE_NONE, nullptr)) {
    return false;
  }
  if (g_key_file_get_boolean(key_file, "Desktop Entry", "Hidden", nullptr)) {
    return false;
  }
  if (g_key_file_has_key(key_file, "Desktop Entry", "X-GNOME-Autostart-enabled",
                         nullptr) &&
      !g_key_file_get_boolean(key_file, "Desktop Entry",
                              "X-GNOME-Autostart-enabled", nullptr)) {
    return false;
  }
  return true;
}

static std::string EscapeDesktopExec(const std::string& exe) {
  std::string quoted = "\"";
  quoted.reserve(exe.size() + 8);
  for (char ch : exe) {
    if (ch == '"' || ch == '`' || ch == '$' || ch == '\\') {
      quoted.push_back('\\');
      quoted.push_back(ch);
    } else if (ch == '%') {
      quoted.append("%%");
    } else {
      quoted.push_back(ch);
    }
  }
  quoted.push_back('"');
  return quoted;
}

bool fetu_set_autostart_enabled(bool enabled) {
  g_autofree gchar* path = AutostartDesktopPath();
  if (!enabled) {
    if (g_file_test(path, G_FILE_TEST_EXISTS)) {
      return g_unlink(path) == 0;
    }
    return true;
  }

  g_autofree gchar* dir = AutostartDirPath();
  if (g_mkdir_with_parents(dir, 0700) != 0) {
    return false;
  }
  const std::string exe = ResolveExecutablePath();
  if (exe.empty()) {
    return false;
  }

  g_autoptr(GKeyFile) key_file = g_key_file_new();
  g_key_file_set_string(key_file, "Desktop Entry", "Type", "Application");
  g_key_file_set_string(key_file, "Desktop Entry", "Name", "Fetu");
  const std::string exec_value = EscapeDesktopExec(exe);
  g_key_file_set_string(key_file, "Desktop Entry", "Exec", exec_value.c_str());
  g_key_file_set_boolean(key_file, "Desktop Entry", "X-GNOME-Autostart-enabled",
                         TRUE);
  g_key_file_set_boolean(key_file, "Desktop Entry", "Terminal", FALSE);
  g_key_file_set_string(key_file, "Desktop Entry", "Categories", "Network;");
  return g_key_file_save_to_file(key_file, path, nullptr) != FALSE;
}
