#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "desktop_apps.h"
#include "desktop_shell.h"
#include "desktop_state.h"
#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  FetuDesktopShell* desktop_shell;
  FetuDesktopApps* desktop_apps;
  FetuWindowBounds bounds;
  gboolean is_x11;
  gboolean start_minimized;
  gboolean quit_requested;
  gboolean quit_pending;
  guint quit_timer_id;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static gboolean HasMinimizedFlag(gchar** argv) {
  if (argv == nullptr) {
    return FALSE;
  }
  for (int i = 0; argv[i] != nullptr; ++i) {
    if (g_strcmp0(argv[i], "--minimized") == 0 ||
        g_strcmp0(argv[i], "--tray") == 0) {
      return TRUE;
    }
  }
  return FALSE;
}

static void PresentMainWindow(MyApplication* self) {
  if (self->window == nullptr) {
    return;
  }
  if (self->is_x11 && !self->bounds.maximized && self->bounds.has_position) {
    gtk_window_move(self->window, self->bounds.left, self->bounds.top);
  }
  gtk_widget_show(GTK_WIDGET(self->window));
  if (self->bounds.maximized) {
    gtk_window_maximize(self->window);
  }
  gtk_window_present(self->window);
}

static void PerformQuit(MyApplication* self) {
  if (self->quit_requested) {
    return;
  }
  self->quit_pending = FALSE;
  self->quit_requested = TRUE;
  if (self->quit_timer_id != 0) {
    g_source_remove(self->quit_timer_id);
    self->quit_timer_id = 0;
  }
  fetu_save_window_bounds(self->bounds);
  if (self->window != nullptr) {
    GtkWindow* win = self->window;
    self->window = nullptr;
    gtk_widget_destroy(GTK_WIDGET(win));
  }
  g_application_quit(G_APPLICATION(self));
}

static gboolean OnQuitTimeout(gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->quit_timer_id = 0;
  PerformQuit(self);
  return G_SOURCE_REMOVE;
}

static void RequestQuit(MyApplication* self) {
  if (self->quit_requested || self->quit_pending) {
    return;
  }
  self->quit_pending = TRUE;
  if (self->desktop_shell != nullptr) {
    if (self->quit_timer_id == 0) {
      self->quit_timer_id = g_timeout_add(1500, OnQuitTimeout, self);
    }
    fetu_desktop_shell_emit_tray_action(self->desktop_shell, "quit");
  } else {
    PerformQuit(self);
  }
}

static gboolean OnQuitAccel(GtkAccelGroup* /*accel*/,
                            GObject* /*acceleratable*/,
                            guint /*keyval*/,
                            GdkModifierType /*modifier*/,
                            gpointer user_data) {
  RequestQuit(MY_APPLICATION(user_data));
  return TRUE;
}

static void OnShowCallback(gpointer user_data) {
  PresentMainWindow(MY_APPLICATION(user_data));
}

static void OnRequestQuitCallback(gpointer user_data) {
  RequestQuit(MY_APPLICATION(user_data));
}

static void OnConfirmQuitCallback(gpointer user_data) {
  PerformQuit(MY_APPLICATION(user_data));
}

static void OnWindowDestroy(GtkWidget* /*widget*/, gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->window = nullptr;
}

static gboolean OnWindowDeleteEvent(GtkWidget* widget,
                                    GdkEvent* /*event*/,
                                    gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  fetu_save_window_bounds(self->bounds);
  if (!self->quit_requested && fetu_desktop_shell_has_tray(self->desktop_shell)) {
    gtk_widget_hide(widget);
    return TRUE;
  }
  if (!self->quit_requested) {
    RequestQuit(self);
    return TRUE;
  }
  return FALSE;
}

static gboolean OnWindowConfigure(GtkWidget* widget,
                                  GdkEventConfigure* /*event*/,
                                  gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->window == nullptr || !gtk_widget_get_visible(widget) ||
      self->bounds.maximized) {
    return FALSE;
  }
  gint w = 0;
  gint h = 0;
  gtk_window_get_size(self->window, &w, &h);
  if (w >= 360 && h >= 480) {
    self->bounds.width = w;
    self->bounds.height = h;
    if (self->is_x11) {
      gint x = 0;
      gint y = 0;
      gtk_window_get_position(self->window, &x, &y);
      self->bounds.left = x;
      self->bounds.top = y;
      self->bounds.has_position = TRUE;
    }
  }
  return FALSE;
}

static gboolean OnWindowStateEvent(GtkWidget* /*widget*/,
                                   GdkEventWindowState* event,
                                   gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if ((event->new_window_state & GDK_WINDOW_STATE_WITHDRAWN) != 0) {
    return FALSE;
  }
  self->bounds.maximized =
      (event->new_window_state & GDK_WINDOW_STATE_MAXIMIZED) != 0;
  return FALSE;
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->window != nullptr) {
    PresentMainWindow(self);
    return;
  }

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;

  gboolean use_header_bar = TRUE;
  self->is_x11 = FALSE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    self->is_x11 = TRUE;
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Fetu");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, "Fetu");
  }

  GdkGeometry hints = {};
  hints.min_width = 360;
  hints.min_height = 480;
  gtk_window_set_geometry_hints(window, nullptr, &hints, GDK_HINT_MIN_SIZE);

  self->bounds = fetu_load_window_bounds();
  gtk_window_set_default_size(window, self->bounds.width, self->bounds.height);
  if (self->is_x11 && self->bounds.has_position) {
    gtk_window_move(window, self->bounds.left, self->bounds.top);
  }
  if (self->bounds.maximized) {
    gtk_window_maximize(window);
  }

  g_signal_connect(window, "destroy", G_CALLBACK(OnWindowDestroy), self);
  g_signal_connect(window, "delete-event", G_CALLBACK(OnWindowDeleteEvent),
                   self);
  g_signal_connect(window, "configure-event", G_CALLBACK(OnWindowConfigure),
                   self);
  g_signal_connect(window, "window-state-event",
                   G_CALLBACK(OnWindowStateEvent), self);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project,
                                                self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  FetuDesktopShellCallbacks shell_callbacks;
  shell_callbacks.on_show_window = OnShowCallback;
  shell_callbacks.on_request_quit = OnRequestQuitCallback;
  shell_callbacks.on_confirm_quit = OnConfirmQuitCallback;
  shell_callbacks.user_data = self;
  self->desktop_shell = fetu_desktop_shell_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      shell_callbacks);
  self->desktop_apps = fetu_desktop_apps_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)));

  // Ctrl+Q cleanly requests quit instead of hiding to tray.
  GtkAccelGroup* accel = gtk_accel_group_new();
  gtk_window_add_accel_group(window, accel);
  GClosure* quit_closure =
      g_cclosure_new(G_CALLBACK(OnQuitAccel), self, nullptr);
  gtk_accel_group_connect(accel, GDK_KEY_q, GDK_CONTROL_MASK,
                          GTK_ACCEL_VISIBLE, quit_closure);
  g_object_unref(accel);

  if (!self->start_minimized ||
      !fetu_desktop_shell_has_tray(self->desktop_shell)) {
    gtk_widget_show(GTK_WIDGET(window));
    gtk_widget_grab_focus(GTK_WIDGET(view));
  }
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  gchar** argv = arguments != nullptr ? *arguments : nullptr;
  const gboolean start_minimized = HasMinimizedFlag(argv);

  if (g_application_get_is_remote(application)) {
    if (!start_minimized) {
      g_application_activate(application);
    }
    *exit_status = 0;
    return TRUE;
  }

  self->start_minimized = start_minimized;
  // Strip out the first argument as it is the binary name.
  if (argv != nullptr && argv[0] != nullptr) {
    self->dart_entrypoint_arguments = g_strdupv(argv + 1);
  }
  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->quit_timer_id != 0) {
    g_source_remove(self->quit_timer_id);
    self->quit_timer_id = 0;
  }
  fetu_save_window_bounds(self->bounds);
  fetu_desktop_apps_free(self->desktop_apps);
  self->desktop_apps = nullptr;
  fetu_desktop_shell_free(self->desktop_shell);
  self->desktop_shell = nullptr;
  self->window = nullptr;
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
#if GLIB_CHECK_VERSION(2, 74, 0)
  const GApplicationFlags flags = G_APPLICATION_DEFAULT_FLAGS;
#else
  const GApplicationFlags flags = G_APPLICATION_FLAGS_NONE;
#endif
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID,
                                     "flags", flags,
                                     nullptr));
}
