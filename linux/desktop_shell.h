#ifndef LINUX_DESKTOP_SHELL_H_
#define LINUX_DESKTOP_SHELL_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

struct FetuDesktopShell;

typedef void (*FetuVoidCallback)(gpointer user_data);

struct FetuDesktopShellCallbacks {
  FetuVoidCallback on_show_window = nullptr;
  FetuVoidCallback on_request_quit = nullptr;
  FetuVoidCallback on_confirm_quit = nullptr;
  gpointer user_data = nullptr;
};

FetuDesktopShell* fetu_desktop_shell_new(
    FlBinaryMessenger* messenger,
    const FetuDesktopShellCallbacks& callbacks);

void fetu_desktop_shell_free(FetuDesktopShell* shell);

bool fetu_desktop_shell_has_tray(const FetuDesktopShell* shell);

void fetu_desktop_shell_emit_tray_action(FetuDesktopShell* shell,
                                         const char* action);

#endif  // LINUX_DESKTOP_SHELL_H_
