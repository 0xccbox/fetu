#include "desktop_apps.h"

#include <flutter/standard_method_codec.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <shellapi.h>
#include <tlhelp32.h>
#include <wincodec.h>
#include <windows.h>
#include <wrl/client.h>
#include <winver.h>

#include <algorithm>
#include <cwchar>
#include <cwctype>
#include <iterator>
#include <map>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "utils.h"

namespace {

constexpr char kChannelName[] = "com.fetu.app/desktop_apps";
constexpr size_t kMaxProcesses = 600;
constexpr size_t kMaxPrograms = 500;
constexpr size_t kMaxIconBytes = 16u << 20;

class ScopedCom {
 public:
  ScopedCom() {
    hr_ = ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  }
  ~ScopedCom() {
    if (SUCCEEDED(hr_)) {
      ::CoUninitialize();
    }
  }

  ScopedCom(const ScopedCom&) = delete;
  ScopedCom& operator=(const ScopedCom&) = delete;

 private:
  HRESULT hr_ = E_FAIL;
};

std::wstring LowerAscii(std::wstring value) {
  std::transform(value.begin(), value.end(), value.begin(),
                 [](wchar_t ch) { return static_cast<wchar_t>(std::towlower(ch)); });
  return value;
}

bool EndsWithNoCase(const std::wstring& value, const std::wstring& suffix) {
  if (value.size() < suffix.size()) {
    return false;
  }
  const std::wstring tail =
      LowerAscii(value.substr(value.size() - suffix.size()));
  return tail == LowerAscii(suffix);
}

std::wstring TrimWhitespace(const std::wstring& value) {
  size_t begin = 0;
  while (begin < value.size() &&
         std::iswspace(static_cast<wint_t>(value[begin])) != 0) {
    ++begin;
  }
  size_t end = value.size();
  while (end > begin &&
         std::iswspace(static_cast<wint_t>(value[end - 1])) != 0) {
    --end;
  }
  return value.substr(begin, end - begin);
}

std::wstring BaseName(const std::wstring& path) {
  const size_t pos = path.find_last_of(L"\\/");
  return pos == std::wstring::npos ? path : path.substr(pos + 1);
}

struct ProgramRecord {
  std::wstring label;
  std::wstring path;
};

struct ProcessRecord {
  std::wstring name;
  std::wstring path;
  std::wstring description;
};

std::wstring ReadRegistryString(HKEY key, const wchar_t* name) {
  DWORD type = 0;
  DWORD size = 0;
  if (::RegQueryValueExW(key, name, nullptr, &type, nullptr, &size) !=
      ERROR_SUCCESS) {
    return L"";
  }
  if ((type != REG_SZ && type != REG_EXPAND_SZ) || size < sizeof(wchar_t)) {
    return L"";
  }
  const size_t char_count = size / sizeof(wchar_t);
  std::wstring value(char_count + 2, L'\0');
  DWORD read_bytes = static_cast<DWORD>((char_count + 1) * sizeof(wchar_t));
  if (::RegQueryValueExW(key, name, nullptr, &type,
                         reinterpret_cast<LPBYTE>(value.data()),
                         &read_bytes) != ERROR_SUCCESS) {
    return L"";
  }
  value.resize(
      std::min<size_t>(char_count + 1, read_bytes / sizeof(wchar_t)));
  value.push_back(L'\0');
  value.resize(wcslen(value.c_str()));
  if (type == REG_EXPAND_SZ && value.find(L'%') != std::wstring::npos) {
    const DWORD needed = ::ExpandEnvironmentStringsW(value.c_str(), nullptr, 0);
    if (needed > 0) {
      std::wstring expanded(needed, L'\0');
      const DWORD written =
          ::ExpandEnvironmentStringsW(value.c_str(), expanded.data(), needed);
      if (written > 0 && written <= needed) {
        expanded.resize(wcslen(expanded.c_str()));
        return expanded;
      }
    }
  }
  return value;
}

DWORD ReadRegistryDword(HKEY key, const wchar_t* name) {
  DWORD type = 0;
  DWORD value = 0;
  DWORD size = sizeof(value);
  if (::RegQueryValueExW(key, name, nullptr, &type,
                         reinterpret_cast<LPBYTE>(&value), &size) !=
      ERROR_SUCCESS ||
      type != REG_DWORD) {
    return 0;
  }
  return value;
}

bool ResolveShortcut(const std::wstring& lnk_path, std::wstring* target) {
  Microsoft::WRL::ComPtr<IShellLinkW> link;
  HRESULT hr = ::CoCreateInstance(CLSID_ShellLink, nullptr,
                                  CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(link.GetAddressOf()));
  if (FAILED(hr)) {
    return false;
  }
  Microsoft::WRL::ComPtr<IPersistFile> file;
  hr = link->QueryInterface(IID_PPV_ARGS(file.GetAddressOf()));
  if (FAILED(hr)) {
    return false;
  }
  if (FAILED(file->Load(lnk_path.c_str(), STGM_READ))) {
    return false;
  }
  wchar_t buffer[MAX_PATH * 4] = {};
  hr = link->GetPath(buffer, static_cast<int>(std::size(buffer)), nullptr, 0);
  if (FAILED(hr) || buffer[0] == L'\0') {
    return false;
  }
  *target = buffer;
  return true;
}

void CollectShortcuts(const std::wstring& dir,
                      std::vector<ProgramRecord>* out,
                      int depth) {
  if (depth > 5 || out->size() >= kMaxPrograms) {
    return;
  }
  WIN32_FIND_DATAW data = {};
  const std::wstring pattern = dir + L"\\*";
  HANDLE find = ::FindFirstFileW(pattern.c_str(), &data);
  if (find == INVALID_HANDLE_VALUE) {
    return;
  }
  do {
    if (wcscmp(data.cFileName, L".") == 0 ||
        wcscmp(data.cFileName, L"..") == 0) {
      continue;
    }
    const std::wstring full = dir + L"\\" + data.cFileName;
    if ((data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
      CollectShortcuts(full, out, depth + 1);
      continue;
    }
    if (!EndsWithNoCase(full, L".lnk")) {
      continue;
    }
    std::wstring target;
    if (!ResolveShortcut(full, &target) || !EndsWithNoCase(target, L".exe")) {
      continue;
    }
    std::wstring label = data.cFileName;
    label.resize(label.size() - 4);
    label = TrimWhitespace(label);
    if (label.empty()) {
      label = BaseName(target);
    }
    out->push_back({label, target});
    if (out->size() >= kMaxPrograms) {
      break;
    }
  } while (::FindNextFileW(find, &data));
  ::FindClose(find);
}

std::wstring ParseIconExecutable(const std::wstring& raw) {
  std::wstring value = TrimWhitespace(raw);
  if (!value.empty() && value.front() == L'@') {
    value = TrimWhitespace(value.substr(1));
  }
  if (value.empty()) {
    return L"";
  }
  if (value.front() == L'"') {
    const size_t close = value.find(L'"', 1);
    if (close != std::wstring::npos) {
      value = value.substr(1, close - 1);
    }
  } else {
    const size_t comma = value.find(L',');
    if (comma != std::wstring::npos) {
      value = value.substr(0, comma);
    }
  }
  value = TrimWhitespace(value);
  if (!EndsWithNoCase(value, L".exe")) {
    return L"";
  }
  return value;
}

void CollectRegistryPrograms(const wchar_t* root_path,
                             HKEY root,
                             std::vector<ProgramRecord>* out) {
  HKEY uninstall = nullptr;
  if (::RegOpenKeyExW(root, root_path, 0, KEY_READ | KEY_WOW64_64KEY,
                      &uninstall) != ERROR_SUCCESS) {
    return;
  }
  for (DWORD index = 0; out->size() < kMaxPrograms; ++index) {
    wchar_t name[512] = {};
    DWORD name_len = static_cast<DWORD>(std::size(name));
    const LONG res = ::RegEnumKeyExW(uninstall, index, name, &name_len, nullptr,
                                     nullptr, nullptr, nullptr);
    if (res == ERROR_NO_MORE_ITEMS) {
      break;
    }
    if (res != ERROR_SUCCESS) {
      continue;
    }
    HKEY item = nullptr;
    if (::RegOpenKeyExW(uninstall, name, 0, KEY_READ | KEY_WOW64_64KEY,
                        &item) != ERROR_SUCCESS) {
      continue;
    }
    if (ReadRegistryDword(item, L"SystemComponent") != 0 ||
        !ReadRegistryString(item, L"ParentKeyName").empty()) {
      ::RegCloseKey(item);
      continue;
    }
    const std::wstring display_name =
        TrimWhitespace(ReadRegistryString(item, L"DisplayName"));
    const std::wstring exe =
        ParseIconExecutable(ReadRegistryString(item, L"DisplayIcon"));
    ::RegCloseKey(item);
    if (display_name.empty() || exe.empty()) {
      continue;
    }
    out->push_back({display_name, exe});
  }
  ::RegCloseKey(uninstall);
}

std::vector<ProgramRecord> ListInstalledPrograms() {
  ScopedCom com;
  std::vector<ProgramRecord> records;
  const int csidl_dirs[] = {CSIDL_COMMON_PROGRAMS, CSIDL_PROGRAMS};
  for (const int csidl : csidl_dirs) {
    wchar_t folder[MAX_PATH] = {};
    if (SUCCEEDED(::SHGetFolderPathW(nullptr, csidl | CSIDL_FLAG_CREATE,
                                     nullptr, 0, folder))) {
      CollectShortcuts(folder, &records, 0);
    }
  }
  CollectRegistryPrograms(
      L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall",
      HKEY_LOCAL_MACHINE, &records);
  CollectRegistryPrograms(
      L"SOFTWARE\\WOW6432Node\\Microsoft\\Windows\\CurrentVersion\\Uninstall",
      HKEY_LOCAL_MACHINE, &records);
  CollectRegistryPrograms(
      L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall", HKEY_CURRENT_USER,
      &records);

  std::vector<ProgramRecord> unique;
  std::set<std::wstring> seen;
  for (auto& record : records) {
    const std::wstring key = LowerAscii(record.path);
    if (record.label.empty() || record.path.empty() || !seen.insert(key).second) {
      continue;
    }
    unique.push_back(std::move(record));
  }
  return unique;
}

std::wstring FileDescription(const std::wstring& path) {
  DWORD ignored = 0;
  const DWORD size = ::GetFileVersionInfoSizeW(path.c_str(), &ignored);
  if (size == 0) {
    return L"";
  }
  std::vector<BYTE> buffer(size);
  if (!::GetFileVersionInfoW(path.c_str(), 0, size, buffer.data())) {
    return L"";
  }
  struct Translation {
    WORD language;
    WORD codepage;
  };
  Translation* translations = nullptr;
  UINT translations_size = 0;
  if (!::VerQueryValueW(buffer.data(), L"\\VarFileInfo\\Translation",
                        reinterpret_cast<void**>(&translations),
                        &translations_size) ||
      translations == nullptr || translations_size < sizeof(Translation)) {
    return L"";
  }
  wchar_t query[128] = {};
  swprintf_s(query, L"\\StringFileInfo\\%04x%04x\\FileDescription",
             translations[0].language, translations[0].codepage);
  wchar_t* description = nullptr;
  UINT description_size = 0;
  if (!::VerQueryValueW(buffer.data(), query,
                        reinterpret_cast<void**>(&description),
                        &description_size) ||
      description == nullptr) {
    return L"";
  }
  return TrimWhitespace(std::wstring(description));
}

std::vector<ProcessRecord> ListRunningProcesses() {
  std::vector<ProcessRecord> records;
  HANDLE snapshot = ::CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) {
    return records;
  }
  const DWORD own_pid = ::GetCurrentProcessId();
  wchar_t windows_dir[MAX_PATH] = {};
  const UINT windows_dir_len =
      ::GetWindowsDirectoryW(windows_dir, MAX_PATH);
  const std::wstring windows_prefix = windows_dir_len > 0
      ? LowerAscii(std::wstring(windows_dir, windows_dir_len)) + L"\\"
      : L"";
  PROCESSENTRY32W entry = {};
  entry.dwSize = sizeof(entry);
  if (::Process32FirstW(snapshot, &entry)) {
    do {
      if (records.size() >= kMaxProcesses) {
        break;
      }
      if (entry.th32ProcessID == 0 || entry.th32ProcessID == 4 ||
          entry.th32ProcessID == own_pid) {
        continue;
      }
      HANDLE process = ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE,
                                     entry.th32ProcessID);
      if (process == nullptr) {
        continue;
      }
      std::wstring path(32768, L'\0');
      DWORD path_len = static_cast<DWORD>(path.size());

      const BOOL ok =
          ::QueryFullProcessImageNameW(process, 0, path.data(), &path_len);
      ::CloseHandle(process);
      if (!ok || path_len == 0) {
        continue;
      }
      path.resize(path_len);
      std::wstring name = BaseName(path);
      if (name.empty()) {
        name = entry.szExeFile;
      }
      if (name.empty()) {
        continue;
      }
      std::wstring description;
      const std::wstring lower_path = LowerAscii(path);
      if (windows_prefix.empty() ||
          lower_path.rfind(windows_prefix, 0) != 0) {
        description = FileDescription(path);
      }
      records.push_back({name, path, std::move(description)});
    } while (::Process32NextW(snapshot, &entry));
  }
  ::CloseHandle(snapshot);
  return records;
}

HICON ExtractIconForPath(const std::wstring& path) {
  HICON icon = nullptr;
  const HRESULT hr = ::SHDefExtractIconW(path.c_str(), 0, 0, &icon, nullptr,
                                         MAKELONG(64, 64));
  if (SUCCEEDED(hr) && icon != nullptr) {
    return icon;
  }
  SHFILEINFOW info = {};
  if (::SHGetFileInfoW(path.c_str(), 0, &info, sizeof(info),
                       SHGFI_ICON | SHGFI_LARGEICON) != 0 &&
      info.hIcon != nullptr) {
    return info.hIcon;
  }
  return nullptr;
}

std::vector<uint8_t> EncodeIconToPng(HICON icon) {
  std::vector<uint8_t> empty;
  if (icon == nullptr) {
    return empty;
  }
  Microsoft::WRL::ComPtr<IWICImagingFactory> factory;
  HRESULT hr = ::CoCreateInstance(
      CLSID_WICImagingFactory, nullptr, CLSCTX_INPROC_SERVER,
      IID_PPV_ARGS(factory.GetAddressOf()));
  if (FAILED(hr)) {
    return empty;
  }
  Microsoft::WRL::ComPtr<IWICBitmap> bitmap;
  hr = factory->CreateBitmapFromHICON(icon, bitmap.GetAddressOf());
  if (FAILED(hr)) {
    return empty;
  }
  Microsoft::WRL::ComPtr<IStream> stream;
  hr = ::CreateStreamOnHGlobal(nullptr, TRUE, stream.GetAddressOf());
  if (FAILED(hr)) {
    return empty;
  }
  Microsoft::WRL::ComPtr<IWICBitmapEncoder> encoder;
  hr = factory->CreateEncoder(GUID_ContainerFormatPng, nullptr,
                              encoder.GetAddressOf());
  if (FAILED(hr) || FAILED(encoder->Initialize(stream.Get(),
                                               WICBitmapEncoderNoCache))) {
    return empty;
  }
  Microsoft::WRL::ComPtr<IWICBitmapFrameEncode> frame;
  hr = encoder->CreateNewFrame(frame.GetAddressOf(), nullptr);
  if (FAILED(hr) || FAILED(frame->Initialize(nullptr))) {
    return empty;
  }
  UINT width = 0;
  UINT height = 0;
  bitmap->GetSize(&width, &height);
  if (width == 0 || height == 0) {
    return empty;
  }
  frame->SetSize(width, height);
  WICPixelFormatGUID format = GUID_WICPixelFormat32bppBGRA;
  frame->SetPixelFormat(&format);
  if (FAILED(frame->WriteSource(bitmap.Get(), nullptr)) ||
      FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return empty;
  }
  STATSTG stat = {};
  if (FAILED(stream->Stat(&stat, STATFLAG_NONAME)) ||
      stat.cbSize.QuadPart == 0 || stat.cbSize.QuadPart > kMaxIconBytes) {
    return empty;
  }
  HGLOBAL global = nullptr;
  if (FAILED(::GetHGlobalFromStream(stream.Get(), &global)) ||
      global == nullptr) {
    return empty;
  }
  void* data = ::GlobalLock(global);
  if (data == nullptr) {
    return empty;
  }
  std::vector<uint8_t> bytes(static_cast<size_t>(stat.cbSize.QuadPart));
  memcpy(bytes.data(), data, bytes.size());
  ::GlobalUnlock(global);
  return bytes;
}

std::wstring ReadStringArg(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(key));
  if (it == map.end()) {
    return L"";
  }
  const auto* value = std::get_if<std::string>(&it->second);
  if (value == nullptr) {
    return L"";
  }
  const int needed =
      ::MultiByteToWideChar(CP_UTF8, 0, value->data(),
                            static_cast<int>(value->size()), nullptr, 0);
  if (needed <= 0) {
    return L"";
  }
  std::wstring out(static_cast<size_t>(needed), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, value->data(),
                        static_cast<int>(value->size()), out.data(), needed);
  return out;
}

}  // namespace

DesktopApps::DesktopApps(flutter::BinaryMessenger* messenger) {
  if (messenger == nullptr) {
    return;
  }
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kChannelName, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) { HandleMethodCall(call, std::move(result)); });
}

void DesktopApps::Dispose() {
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
  icon_cache_.clear();
}

void DesktopApps::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "listInstalledPrograms") {
    flutter::EncodableList list;
    for (const auto& record : ListInstalledPrograms()) {
      flutter::EncodableMap item;
      item[flutter::EncodableValue("label")] =
          flutter::EncodableValue(Utf8FromUtf16(record.label.c_str()));
      item[flutter::EncodableValue("path")] =
          flutter::EncodableValue(Utf8FromUtf16(record.path.c_str()));
      item[flutter::EncodableValue("iconKey")] =
          flutter::EncodableValue(Utf8FromUtf16(record.path.c_str()));
      list.push_back(flutter::EncodableValue(std::move(item)));
    }
    result->Success(flutter::EncodableValue(std::move(list)));
    return;
  }
  if (method == "listRunningProcesses") {
    flutter::EncodableList list;
    for (const auto& record : ListRunningProcesses()) {
      flutter::EncodableMap item;
      item[flutter::EncodableValue("name")] =
          flutter::EncodableValue(Utf8FromUtf16(record.name.c_str()));
      item[flutter::EncodableValue("path")] =
          flutter::EncodableValue(Utf8FromUtf16(record.path.c_str()));
      if (!record.description.empty()) {
        item[flutter::EncodableValue("description")] = flutter::EncodableValue(
            Utf8FromUtf16(record.description.c_str()));
      }
      list.push_back(flutter::EncodableValue(std::move(item)));
    }
    result->Success(flutter::EncodableValue(std::move(list)));
    return;
  }
  if (method == "getProgramIcon") {
    std::wstring key;
    if (const auto* map =
            std::get_if<flutter::EncodableMap>(call.arguments())) {
      key = ReadStringArg(*map, "key");
    }
    result->Success(flutter::EncodableValue(LoadProgramIcon(key)));
    return;
  }
  result->NotImplemented();
}

std::vector<uint8_t> DesktopApps::LoadProgramIcon(const std::wstring& key) {
  if (key.empty()) {
    return {};
  }
  const auto cached = icon_cache_.find(key);
  if (cached != icon_cache_.end()) {
    return cached->second;
  }
  ScopedCom com;
  HICON icon = ExtractIconForPath(key);
  std::vector<uint8_t> png;
  if (icon != nullptr) {
    png = EncodeIconToPng(icon);
    ::DestroyIcon(icon);
  }
  if (png.empty()) {
    return png;
  }
  if (icon_cache_.size() >= 256) {
    icon_cache_.clear();
  }
  icon_cache_[key] = png;
  return png;
}
