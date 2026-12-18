#include "desktop_apps.h"

#include <gdk-pixbuf/gdk-pixbuf.h>
#include <glib.h>
#include <gtk/gtk.h>
#include <limits.h>
#include <stdlib.h>
#include <unistd.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>

namespace {

constexpr char kChannelName[] = "com.fetu.app/desktop_apps";
constexpr size_t kMaxPrograms = 500;
constexpr size_t kMaxProcesses = 600;
constexpr size_t kMaxIconBytes = 8u << 20;
constexpr int kIconSize = 64;

struct ProgramRecord {
  std::string label;
  std::string path;
  std::string icon_key;
};

struct ProcessRecord {
  std::string name;
  std::string path;
};

std::string ReadStringArg(FlValue* args, const char* key) {
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
    return "";
  }
  FlValue* value = fl_value_lookup_string(args, key);
  if (value == nullptr || fl_value_get_type(value) != FL_VALUE_TYPE_STRING) {
    return "";
  }
  const gchar* text = fl_value_get_string(value);
  return text != nullptr ? std::string(text) : "";
}

bool ParseDesktopEntry(const std::string& path, ProgramRecord* out) {
  g_autoptr(GKeyFile) key_file = g_key_file_new();
  if (!g_key_file_load_from_file(key_file, path.c_str(), G_KEY_FILE_NONE,
                                 nullptr)) {
    return false;
  }
  const gchar* group = "Desktop Entry";
  if (!g_key_file_has_group(key_file, group)) {
    return false;
  }
  g_autofree gchar* type = g_key_file_get_string(key_file, group, "Type", nullptr);
  if (type == nullptr || g_strcmp0(type, "Application") != 0) {
    return false;
  }
  if (g_key_file_get_boolean(key_file, group, "NoDisplay", nullptr) ||
      g_key_file_get_boolean(key_file, group, "Hidden", nullptr) ||
      g_key_file_get_boolean(key_file, group, "Terminal", nullptr)) {
    return false;
  }
  g_autofree gchar* exec = g_key_file_get_string(key_file, group, "Exec", nullptr);
  if (exec == nullptr || exec[0] == '\0') {
    return false;
  }
  gint argc = 0;
  g_auto(GStrv) argv = nullptr;
  if (!g_shell_parse_argv(exec, &argc, &argv, nullptr) || argv == nullptr) {
    return false;
  }
  int index = 0;
  if (index < argc && g_strcmp0(argv[index], "env") == 0) {
    index++;
    while (index < argc) {
      const char* arg = argv[index];
      if (g_strcmp0(arg, "--") == 0) {
        index++;
        break;
      }
      if (g_strcmp0(arg, "-u") == 0 || g_strcmp0(arg, "--unset") == 0 ||
          g_strcmp0(arg, "-C") == 0 || g_strcmp0(arg, "--chdir") == 0) {
        index += 2;
        continue;
      }
      if (arg[0] == '-') {
        index++;
        continue;
      }
      if (std::strchr(arg, '=') != nullptr) {
        index++;
        continue;
      }
      break;
    }
  }
  if (index >= argc) {
    return false;
  }
  const std::string command = argv[index];
  g_autofree gchar* resolved = nullptr;
  if (g_path_is_absolute(command.c_str())) {
    resolved = g_strdup(command.c_str());
  } else {
    resolved = g_find_program_in_path(command.c_str());
  }
  if (resolved == nullptr || resolved[0] == '\0') {
    return false;
  }
  // Симлинк /usr/bin/app может указывать на /opt/app/app — берём реальный путь,
  // чтобы маска папки не накрыла весь /usr/bin. Snap-обёртки не раскрываем:
  // /snap/bin/app ведёт на /usr/bin/snap и потерял бы имя процесса.
  std::string exe_path = resolved;
  const bool is_snap =
      g_str_has_prefix(exe_path.c_str(), "/snap/bin/") ||
      g_str_has_prefix(command.c_str(), "/snap/bin/");
  char real_path[PATH_MAX];
  if (!is_snap && realpath(exe_path.c_str(), real_path) != nullptr) {
    exe_path = real_path;
  }
  g_autofree gchar* base = g_path_get_basename(exe_path.c_str());
  if (base == nullptr || base[0] == '\0') {
    return false;
  }
  // Flatpak/скриптовые обёртки не дают надёжного имени процесса.
  if (g_strcmp0(base, "flatpak") == 0 || g_strcmp0(base, "sh") == 0 ||
      g_strcmp0(base, "bash") == 0) {
    return false;
  }
  g_autofree gchar* name = g_key_file_get_locale_string(key_file, group, "Name",
                                                        nullptr, nullptr);
  if (name == nullptr || name[0] == '\0') {
    g_free(name);
    name = g_strdup(base);
  }
  g_autofree gchar* icon = g_key_file_get_string(key_file, group, "Icon", nullptr);
  out->label = name;
  out->path = exe_path;
  out->icon_key = (icon != nullptr && icon[0] != '\0') ? icon : exe_path;
  return true;
}

void CollectDesktopDir(const std::string& dir,
                       std::vector<ProgramRecord>* out,
                       std::set<std::string>* seen) {
  if (out->size() >= kMaxPrograms || !g_file_test(dir.c_str(), G_FILE_TEST_IS_DIR)) {
    return;
  }
  g_autoptr(GDir) handle = g_dir_open(dir.c_str(), 0, nullptr);
  if (handle == nullptr) {
    return;
  }
  const gchar* name = nullptr;
  while ((name = g_dir_read_name(handle)) != nullptr) {
    if (out->size() >= kMaxPrograms) {
      break;
    }
    if (!g_str_has_suffix(name, ".desktop")) {
      continue;
    }
    g_autofree gchar* path = g_build_filename(dir.c_str(), name, nullptr);
    ProgramRecord record;
    if (!ParseDesktopEntry(path, &record)) {
      continue;
    }
    if (record.path.empty() || !seen->insert(record.path).second) {
      continue;
    }
    out->push_back(std::move(record));
  }
}

std::vector<ProgramRecord> ListInstalledPrograms() {
  std::vector<ProgramRecord> records;
  std::set<std::string> seen;
  std::vector<std::string> dirs;
  const gchar* data_home = g_get_user_data_dir();
  if (data_home != nullptr) {
    g_autofree gchar* user_apps =
        g_build_filename(data_home, "applications", nullptr);
    dirs.emplace_back(user_apps);
    g_autofree gchar* flatpak_user = g_build_filename(
        data_home, "flatpak", "exports", "share", "applications", nullptr);
    dirs.emplace_back(flatpak_user);
  }
  const gchar* const* system_dirs = g_get_system_data_dirs();
  if (system_dirs != nullptr) {
    for (int i = 0; system_dirs[i] != nullptr; ++i) {
      g_autofree gchar* apps =
          g_build_filename(system_dirs[i], "applications", nullptr);
      dirs.emplace_back(apps);
    }
  }
  dirs.emplace_back("/usr/share/applications");
  dirs.emplace_back("/var/lib/flatpak/exports/share/applications");
  dirs.emplace_back("/var/lib/snapd/desktop/applications");
  for (const auto& dir : dirs) {
    CollectDesktopDir(dir, &records, &seen);
  }
  return records;
}

std::vector<ProcessRecord> ListRunningProcesses() {
  std::vector<ProcessRecord> records;
  std::set<std::string> seen;
  g_autoptr(GDir) proc = g_dir_open("/proc", 0, nullptr);
  if (proc == nullptr) {
    return records;
  }
  const pid_t own_pid = ::getpid();
  const gchar* entry = nullptr;
  while ((entry = g_dir_read_name(proc)) != nullptr) {
    if (records.size() >= kMaxProcesses) {
      break;
    }
    if (!g_ascii_isdigit(entry[0])) {
      continue;
    }
    const pid_t pid = static_cast<pid_t>(g_ascii_strtoll(entry, nullptr, 10));
    if (pid <= 1 || pid == own_pid) {
      continue;
    }
    g_autofree gchar* link = g_build_filename("/proc", entry, "exe", nullptr);
    g_autofree gchar* target = g_file_read_link(link, nullptr);
    if (target == nullptr || target[0] == '\0') {
      continue;
    }
    std::string path(target);
    const std::string deleted = " (deleted)";
    if (path.size() > deleted.size() &&
        path.compare(path.size() - deleted.size(), deleted.size(), deleted) == 0) {
      continue;
    }
    g_autofree gchar* base = g_path_get_basename(path.c_str());
    if (base == nullptr || base[0] == '\0') {
      continue;
    }
    if (!seen.insert(path).second) {
      continue;
    }
    records.push_back({std::string(base), path});
  }
  return records;
}

std::vector<uint8_t> LoadIconBytes(const std::string& key) {
  std::vector<uint8_t> empty;
  if (key.empty()) {
    return empty;
  }
  GdkPixbuf* pixbuf = nullptr;
  if (g_path_is_absolute(key.c_str()) &&
      g_file_test(key.c_str(), G_FILE_TEST_IS_REGULAR)) {
    pixbuf = gdk_pixbuf_new_from_file_at_size(key.c_str(), kIconSize, kIconSize,
                                              nullptr);
  }
  if (pixbuf == nullptr) {
    GtkIconTheme* theme = gtk_icon_theme_get_default();
    if (theme != nullptr) {
      G_GNUC_BEGIN_IGNORE_DEPRECATIONS
      GtkIconInfo* info = gtk_icon_theme_lookup_icon(
          theme, key.c_str(), kIconSize, GTK_ICON_LOOKUP_FORCE_SIZE);
      G_GNUC_END_IGNORE_DEPRECATIONS
      if (info != nullptr) {
        const gchar* filename = gtk_icon_info_get_filename(info);
        if (filename != nullptr) {
          pixbuf = gdk_pixbuf_new_from_file_at_size(
              filename, kIconSize, kIconSize, nullptr);
        }
        g_object_unref(info);
      }
    }
  }
  if (pixbuf == nullptr) {
    return empty;
  }
  gchar* buffer = nullptr;
  gsize size = 0;
  const gboolean ok = gdk_pixbuf_save_to_bufferv(
      pixbuf, &buffer, &size, "png", nullptr, nullptr, nullptr);
  g_object_unref(pixbuf);
  if (!ok || buffer == nullptr || size == 0 || size > kMaxIconBytes) {
    if (buffer != nullptr) {
      g_free(buffer);
    }
    return empty;
  }
  std::vector<uint8_t> bytes(buffer, buffer + size);
  g_free(buffer);
  return bytes;
}

}  // namespace

struct FetuDesktopApps {
  FlMethodChannel* channel = nullptr;
  std::map<std::string, std::vector<uint8_t>> icon_cache;
};

static void HandleMethodCall(FlMethodChannel* /*channel*/,
                             FlMethodCall* call,
                             gpointer user_data) {
  auto* apps = static_cast<FetuDesktopApps*>(user_data);
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);

  if (g_strcmp0(method, "listInstalledPrograms") == 0) {
    g_autoptr(FlValue) list = fl_value_new_list();
    for (const auto& record : ListInstalledPrograms()) {
      FlValue* item = fl_value_new_map();
      fl_value_set_string_take(item, "label",
                               fl_value_new_string(record.label.c_str()));
      fl_value_set_string_take(item, "path",
                               fl_value_new_string(record.path.c_str()));
      fl_value_set_string_take(item, "iconKey",
                               fl_value_new_string(record.icon_key.c_str()));
      fl_value_append_take(list, item);
    }
    fl_method_call_respond_success(call, list, nullptr);
    return;
  }
  if (g_strcmp0(method, "listRunningProcesses") == 0) {
    g_autoptr(FlValue) list = fl_value_new_list();
    for (const auto& record : ListRunningProcesses()) {
      FlValue* item = fl_value_new_map();
      fl_value_set_string_take(item, "name",
                               fl_value_new_string(record.name.c_str()));
      fl_value_set_string_take(item, "path",
                               fl_value_new_string(record.path.c_str()));
      fl_value_append_take(list, item);
    }
    fl_method_call_respond_success(call, list, nullptr);
    return;
  }
  if (g_strcmp0(method, "getProgramIcon") == 0) {
    const std::string key = ReadStringArg(args, "key");
    auto it = apps->icon_cache.find(key);
    if (it == apps->icon_cache.end()) {
      std::vector<uint8_t> loaded = LoadIconBytes(key);
      if (!loaded.empty()) {
        if (apps->icon_cache.size() >= 256) {
          apps->icon_cache.clear();
        }
        it = apps->icon_cache.emplace(key, std::move(loaded)).first;
      }
    }
    if (it == apps->icon_cache.end() || it->second.empty()) {
      fl_method_call_respond_success(call, nullptr, nullptr);
      return;
    }
    const auto& bytes = it->second;
    g_autoptr(FlValue) icon =
        fl_value_new_uint8_list(bytes.data(), bytes.size());
    fl_method_call_respond_success(call, icon, nullptr);
    return;
  }
  fl_method_call_respond_not_implemented(call, nullptr);
}

FetuDesktopApps* fetu_desktop_apps_new(FlBinaryMessenger* messenger) {
  auto* apps = new FetuDesktopApps();
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  apps->channel =
      fl_method_channel_new(messenger, kChannelName, FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(apps->channel, HandleMethodCall,
                                            apps, nullptr);
  return apps;
}

void fetu_desktop_apps_free(FetuDesktopApps* apps) {
  if (apps == nullptr) {
    return;
  }
  if (apps->channel != nullptr) {
    fl_method_channel_set_method_call_handler(apps->channel, nullptr, nullptr,
                                              nullptr);
    g_clear_object(&apps->channel);
  }
  delete apps;
}
