#include "desktop_shell.h"

#include <dlfcn.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <string>

#include "desktop_state.h"

namespace {

constexpr char kChannelName[] = "com.fetu.app/desktop_shell";

struct AppIndicatorApi {
  void* dl_handle = nullptr;
  void* (*new_indicator)(const gchar*, const gchar*, int) = nullptr;
  void* (*new_with_path)(const gchar*, const gchar*, int, const gchar*) = nullptr;
  void (*set_status)(void*, int) = nullptr;
  void (*set_menu)(void*, GtkMenu*) = nullptr;
  void (*set_title)(void*, const gchar*) = nullptr;
  void (*set_icon_theme_path)(void*, const gchar*) = nullptr;
  void (*set_icon_full)(void*, const gchar*, const gchar*) = nullptr;
};

bool LoadAppIndicatorApi(AppIndicatorApi& api) {
  const char* libs[] = {"libayatana-appindicator3.so.1",
                        "libappindicator3.so.1"};
  for (const char* lib : libs) {
    // RTLD_NODELETE: GLib/GObject type registration inside AppIndicator cannot
    // be safely unmapped by dlclose() at runtime.
    void* handle = dlopen(lib, RTLD_LAZY | RTLD_NODELETE);
    if (handle == nullptr) {
      continue;
    }
    api.new_indicator = reinterpret_cast<void* (*)(const gchar*, const gchar*, int)>(
        dlsym(handle, "app_indicator_new"));
    api.new_with_path = reinterpret_cast<void* (*)(const gchar*, const gchar*, int, const gchar*)>(
        dlsym(handle, "app_indicator_new_with_path"));
    api.set_status = reinterpret_cast<void (*)(void*, int)>(
        dlsym(handle, "app_indicator_set_status"));
    api.set_menu = reinterpret_cast<void (*)(void*, GtkMenu*)>(
        dlsym(handle, "app_indicator_set_menu"));
    api.set_title = reinterpret_cast<void (*)(void*, const gchar*)>(
        dlsym(handle, "app_indicator_set_title"));
    api.set_icon_theme_path = reinterpret_cast<void (*)(void*, const gchar*)>(
        dlsym(handle, "app_indicator_set_icon_theme_path"));
    api.set_icon_full =
        reinterpret_cast<void (*)(void*, const gchar*, const gchar*)>(
            dlsym(handle, "app_indicator_set_icon_full"));
    if (api.new_indicator != nullptr && api.set_status != nullptr &&
        api.set_menu != nullptr) {
      api.dl_handle = handle;
      return true;
    }
  }
  return false;
}

bool IsX11Display() {
#ifdef GDK_WINDOWING_X11
  GdkDisplay* display = gdk_display_get_default();
  return display != nullptr && GDK_IS_X11_DISPLAY(display);
#else
  return false;
#endif
}

std::string ResolveDataDir() {
  g_autoptr(GError) error = nullptr;
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", &error);
  if (exe == nullptr) {
    return "";
  }
  g_autofree gchar* dir = g_path_get_dirname(exe);
  g_autofree gchar* data = g_build_filename(dir, "data", nullptr);
  return std::string(data);
}

std::string ResolveBundledIconPath() {
  const std::string data_dir = ResolveDataDir();
  if (data_dir.empty()) {
    return "";
  }
  g_autofree gchar* icon =
      g_build_filename(data_dir.c_str(), "fetu-icon.png", nullptr);
  if (g_file_test(icon, G_FILE_TEST_IS_REGULAR)) {
    return std::string(icon);
  }
  return "";
}

std::string ResolveIconThemeDir() {
  const std::string data_dir = ResolveDataDir();
  if (data_dir.empty()) {
    return "";
  }
  g_autofree gchar* icons_dir = g_build_filename(data_dir.c_str(), "icons", nullptr);
  g_autofree gchar* themed_file = g_build_filename(
      icons_dir, "hicolor", "128x128", "apps", "fetu-icon.png", nullptr);
  if (g_file_test(themed_file, G_FILE_TEST_IS_REGULAR)) {
    return std::string(icons_dir);
  }
  return "";
}

std::string ReadString(FlValue* map, const char* key, const char* fallback) {
  if (map == nullptr || fl_value_get_type(map) != FL_VALUE_TYPE_MAP) {
    return fallback;
  }
  FlValue* val = fl_value_lookup_string(map, key);
  if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_STRING) {
    const gchar* s = fl_value_get_string(val);
    if (s != nullptr && s[0] != '\0') {
      return std::string(s);
    }
  }
  return fallback;
}

bool ReadBool(FlValue* map, const char* key, bool fallback) {
  if (map == nullptr || fl_value_get_type(map) != FL_VALUE_TYPE_MAP) {
    return fallback;
  }
  FlValue* val = fl_value_lookup_string(map, key);
  if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_BOOL) {
    return fl_value_get_bool(val) != FALSE;
  }
  return fallback;
}

}  // namespace

struct FetuDesktopShell {
  FlMethodChannel* channel = nullptr;
  FetuDesktopShellCallbacks callbacks;
  AppIndicatorApi app_indicator;
  void* indicator = nullptr;
  GtkStatusIcon* status_icon = nullptr;
  GtkWidget* menu = nullptr;
  std::string status_label = "Fetu";
  std::string show_label = "Open Fetu";
  std::string toggle_label;
  std::string quit_label = "Quit";
  bool can_toggle = false;
  bool has_tray = false;
};

static void OnMenuShow(GtkMenuItem* /*item*/, gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  if (shell->callbacks.on_show_window != nullptr) {
    shell->callbacks.on_show_window(shell->callbacks.user_data);
  }
}

static void OnMenuToggle(GtkMenuItem* /*item*/, gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  fetu_desktop_shell_emit_tray_action(shell, "toggle");
}

static void OnMenuQuit(GtkMenuItem* /*item*/, gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  if (shell->callbacks.on_request_quit != nullptr) {
    shell->callbacks.on_request_quit(shell->callbacks.user_data);
  } else {
    fetu_desktop_shell_emit_tray_action(shell, "quit");
  }
}

static void DestroyOwnedMenu(GtkWidget** menu_slot) {
  if (menu_slot != nullptr && *menu_slot != nullptr) {
    GtkWidget* old = *menu_slot;
    *menu_slot = nullptr;
    gtk_widget_destroy(old);
    g_object_unref(old);
  }
}

static void RebuildMenu(FetuDesktopShell* shell) {
  GtkWidget* menu = gtk_menu_new();
  g_object_ref_sink(menu);

  GtkWidget* status_item =
      gtk_menu_item_new_with_label(shell->status_label.c_str());
  gtk_widget_set_sensitive(status_item, FALSE);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), status_item);

  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());

  GtkWidget* show_item =
      gtk_menu_item_new_with_label(shell->show_label.c_str());
  g_signal_connect(show_item, "activate", G_CALLBACK(OnMenuShow), shell);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), show_item);

  if (shell->can_toggle && !shell->toggle_label.empty()) {
    GtkWidget* toggle_item =
        gtk_menu_item_new_with_label(shell->toggle_label.c_str());
    g_signal_connect(toggle_item, "activate", G_CALLBACK(OnMenuToggle), shell);
    gtk_menu_shell_append(GTK_MENU_SHELL(menu), toggle_item);
  }

  gtk_menu_shell_append(GTK_MENU_SHELL(menu), gtk_separator_menu_item_new());

  GtkWidget* quit_item =
      gtk_menu_item_new_with_label(shell->quit_label.c_str());
  g_signal_connect(quit_item, "activate", G_CALLBACK(OnMenuQuit), shell);
  gtk_menu_shell_append(GTK_MENU_SHELL(menu), quit_item);

  gtk_widget_show_all(menu);

  GtkWidget* old_menu = shell->menu;
  shell->menu = menu;
  if (shell->indicator != nullptr && shell->app_indicator.set_menu != nullptr) {
    shell->app_indicator.set_menu(shell->indicator, GTK_MENU(menu));
  }
  DestroyOwnedMenu(&old_menu);
}

G_GNUC_BEGIN_IGNORE_DEPRECATIONS
static void OnStatusIconActivate(GtkStatusIcon* /*icon*/, gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  if (shell->callbacks.on_show_window != nullptr) {
    shell->callbacks.on_show_window(shell->callbacks.user_data);
  }
}

static void OnStatusIconPopup(GtkStatusIcon* icon,
                              guint button,
                              guint activate_time,
                              gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  if (shell->menu == nullptr) {
    RebuildMenu(shell);
  }
  gtk_menu_popup(GTK_MENU(shell->menu), nullptr, nullptr,
                 gtk_status_icon_position_menu, icon, button, activate_time);
}
G_GNUC_END_IGNORE_DEPRECATIONS

static void InitTray(FetuDesktopShell* shell) {
  const std::string theme_dir = ResolveIconThemeDir();
  const gchar* icon_name = theme_dir.empty() ? "network-vpn" : "fetu-icon";
  if (LoadAppIndicatorApi(shell->app_indicator)) {
    // 0 = APP_INDICATOR_CATEGORY_APPLICATION_STATUS, 1 = ACTIVE
    if (!theme_dir.empty() && shell->app_indicator.new_with_path != nullptr) {
      shell->indicator = shell->app_indicator.new_with_path(
          "fetu", icon_name, 0, theme_dir.c_str());
    } else {
      shell->indicator =
          shell->app_indicator.new_indicator("fetu", icon_name, 0);
      if (shell->indicator != nullptr && !theme_dir.empty() &&
          shell->app_indicator.set_icon_theme_path != nullptr) {
        shell->app_indicator.set_icon_theme_path(shell->indicator,
                                                 theme_dir.c_str());
      }
    }
    if (shell->indicator != nullptr) {
      if (shell->app_indicator.set_icon_full != nullptr) {
        shell->app_indicator.set_icon_full(shell->indicator, icon_name, "Fetu");
      }
      shell->app_indicator.set_status(shell->indicator, 1);
      if (shell->app_indicator.set_title != nullptr) {
        shell->app_indicator.set_title(shell->indicator, "Fetu");
      }
      RebuildMenu(shell);
      shell->has_tray = true;
      return;
    }
  }

  // GtkStatusIcon (XEmbed) работает только под X11; на Wayland без
  // AppIndicator иконка не отображается и скрытие окна заблокирует доступ.
  if (!IsX11Display()) {
    return;
  }
  const std::string icon_path = ResolveBundledIconPath();
  G_GNUC_BEGIN_IGNORE_DEPRECATIONS
  if (!icon_path.empty()) {
    shell->status_icon = gtk_status_icon_new_from_file(icon_path.c_str());
  } else {
    shell->status_icon = gtk_status_icon_new_from_icon_name("network-vpn");
  }
  if (shell->status_icon != nullptr) {
    gtk_status_icon_set_tooltip_text(shell->status_icon,
                                     shell->status_label.c_str());
    gtk_status_icon_set_visible(shell->status_icon, TRUE);
    g_signal_connect(shell->status_icon, "activate",
                     G_CALLBACK(OnStatusIconActivate), shell);
    g_signal_connect(shell->status_icon, "popup-menu",
                     G_CALLBACK(OnStatusIconPopup), shell);
    RebuildMenu(shell);
    shell->has_tray = true;
  }
  G_GNUC_END_IGNORE_DEPRECATIONS
}

static void HandleMethodCall(FlMethodChannel* /*channel*/,
                             FlMethodCall* call,
                             gpointer user_data) {
  auto* shell = static_cast<FetuDesktopShell*>(user_data);
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);

  if (g_strcmp0(method, "updateTrayState") == 0) {
    shell->status_label = ReadString(args, "statusLabel", "Fetu");
    shell->show_label = ReadString(args, "showLabel", "Open Fetu");
    shell->toggle_label = ReadString(args, "toggleLabel", "");
    shell->quit_label = ReadString(args, "quitLabel", "Quit");
    shell->can_toggle = ReadBool(args, "canToggle", false);
    RebuildMenu(shell);
    if (shell->indicator != nullptr && shell->app_indicator.set_title != nullptr) {
      shell->app_indicator.set_title(shell->indicator,
                                     shell->status_label.c_str());
    }
    if (shell->status_icon != nullptr) {
      G_GNUC_BEGIN_IGNORE_DEPRECATIONS
      gtk_status_icon_set_tooltip_text(shell->status_icon,
                                       shell->status_label.c_str());
      G_GNUC_END_IGNORE_DEPRECATIONS
    }
    fl_method_call_respond_success(call, nullptr, nullptr);
    return;
  }
  if (g_strcmp0(method, "isAutostartEnabled") == 0) {
    g_autoptr(FlValue) res = fl_value_new_bool(fetu_is_autostart_enabled());
    fl_method_call_respond_success(call, res, nullptr);
    return;
  }
  if (g_strcmp0(method, "setAutostartEnabled") == 0) {
    const bool enabled = ReadBool(args, "enabled", false);
    g_autoptr(FlValue) res =
        fl_value_new_bool(fetu_set_autostart_enabled(enabled));
    fl_method_call_respond_success(call, res, nullptr);
    return;
  }
  if (g_strcmp0(method, "showWindow") == 0) {
    if (shell->callbacks.on_show_window != nullptr) {
      shell->callbacks.on_show_window(shell->callbacks.user_data);
    }
    fl_method_call_respond_success(call, nullptr, nullptr);
    return;
  }
  if (g_strcmp0(method, "confirmQuit") == 0) {
    fl_method_call_respond_success(call, nullptr, nullptr);
    if (shell->callbacks.on_confirm_quit != nullptr) {
      shell->callbacks.on_confirm_quit(shell->callbacks.user_data);
    }
    return;
  }
  fl_method_call_respond_not_implemented(call, nullptr);
}

FetuDesktopShell* fetu_desktop_shell_new(
    FlBinaryMessenger* messenger,
    const FetuDesktopShellCallbacks& callbacks) {
  auto* shell = new FetuDesktopShell();
  shell->callbacks = callbacks;
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  shell->channel =
      fl_method_channel_new(messenger, kChannelName, FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(shell->channel, HandleMethodCall,
                                            shell, nullptr);
  InitTray(shell);
  return shell;
}

void fetu_desktop_shell_free(FetuDesktopShell* shell) {
  if (shell == nullptr) {
    return;
  }
  if (shell->channel != nullptr) {
    fl_method_channel_set_method_call_handler(shell->channel, nullptr, nullptr,
                                              nullptr);
    g_clear_object(&shell->channel);
  }
  if (shell->indicator != nullptr) {
    g_clear_object(&shell->indicator);
  }
  if (shell->status_icon != nullptr) {
    g_clear_object(&shell->status_icon);
  }
  DestroyOwnedMenu(&shell->menu);
  delete shell;
}

bool fetu_desktop_shell_has_tray(const FetuDesktopShell* shell) {
  if (shell == nullptr || !shell->has_tray) {
    return false;
  }
  if (shell->indicator != nullptr) {
    return true;
  }
  if (shell->status_icon != nullptr) {
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    const gboolean embedded =
        gtk_status_icon_is_embedded(shell->status_icon);
    G_GNUC_END_IGNORE_DEPRECATIONS
    return embedded != FALSE;
  }
  return false;
}

void fetu_desktop_shell_emit_tray_action(FetuDesktopShell* shell,
                                         const char* action) {
  if (shell == nullptr || shell->channel == nullptr || action == nullptr) {
    return;
  }
  g_autoptr(FlValue) arg = fl_value_new_string(action);
  fl_method_channel_invoke_method(shell->channel, "onTrayAction", arg, nullptr,
                                  nullptr, nullptr);
}
