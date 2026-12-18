#ifndef LINUX_DESKTOP_APPS_H_
#define LINUX_DESKTOP_APPS_H_

#include <flutter_linux/flutter_linux.h>

struct FetuDesktopApps;

// Platform channel `com.fetu.app/desktop_apps`: installed .desktop programs,
// running processes and themed icons for the desktop Apps routing tab.
FetuDesktopApps* fetu_desktop_apps_new(FlBinaryMessenger* messenger);

void fetu_desktop_apps_free(FetuDesktopApps* apps);

#endif  // LINUX_DESKTOP_APPS_H_
