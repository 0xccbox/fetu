#include "subscription_files.h"

#include <commdlg.h>

#include <algorithm>
#include <cwctype>
#include <string>
#include <thread>
#include <utility>
#include <vector>

namespace {

constexpr char kChannelName[] = "com.fetu.app/subscription_files";
constexpr ULONGLONG kMaxFileBytes = 512ull * 1024ull;
constexpr size_t kPathBufferChars = 32768u;

std::wstring Utf8ToWideStrict(const std::string& input) {
  if (input.empty()) return L"";
  const int needed = ::MultiByteToWideChar(
      CP_UTF8, MB_ERR_INVALID_CHARS, input.c_str(),
      static_cast<int>(input.size()), nullptr, 0);
  if (needed <= 0) return L"";
  std::wstring out(needed, L'\0');
  if (::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, input.c_str(),
                            static_cast<int>(input.size()), out.data(),
                            needed) <= 0) {
    return L"";
  }
  return out;
}

bool IsValidUtf8(const std::string& input) {
  if (input.empty()) return true;
  return ::MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, input.c_str(),
                              static_cast<int>(input.size()), nullptr, 0) > 0;
}

bool IsWindowsReservedName(const std::wstring& name) {
  const size_t dot = name.find(L'.');
  std::wstring stem = dot == std::wstring::npos ? name : name.substr(0, dot);
  std::transform(stem.begin(), stem.end(), stem.begin(),
                 [](wchar_t c) { return static_cast<wchar_t>(::towupper(c)); });
  if (stem == L"CON" || stem == L"PRN" || stem == L"AUX" || stem == L"NUL") {
    return true;
  }
  if (stem.size() == 4 &&
      (stem.rfind(L"COM", 0) == 0 || stem.rfind(L"LPT", 0) == 0) &&
      stem[3] >= L'1' && stem[3] <= L'9') {
    return true;
  }
  return false;
}

std::wstring SanitizeFileName(const std::wstring& raw) {
  const size_t sep = raw.find_last_of(L"\\/");
  std::wstring base = sep == std::wstring::npos ? raw : raw.substr(sep + 1);
  std::wstring clean;
  clean.reserve(base.size());
  for (wchar_t ch : base) {
    if (ch < 0x20 || ch == L'<' || ch == L'>' || ch == L':' || ch == L'"' ||
        ch == L'/' || ch == L'\\' || ch == L'|' || ch == L'?' || ch == L'*') {
      continue;
    }
    clean.push_back(ch);
  }
  while (!clean.empty() && (clean.back() == L'.' || clean.back() == L' ')) {
    clean.pop_back();
  }
  if (clean.empty() || clean == L"." || clean == L"..") {
    return L"fetu-subscriptions.fetu";
  }
  if (IsWindowsReservedName(clean)) {
    clean = L"fetu-" + clean;
  }
  return clean;
}

bool IsRegularNonReparseHandle(HANDLE handle) {
  BY_HANDLE_FILE_INFORMATION info = {};
  if (!::GetFileInformationByHandle(handle, &info)) return false;
  if ((info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0) return false;
  if ((info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) return false;
  return true;
}

bool ReadLimitedFileUtf8(const std::wstring& path, std::string* out_text) {
  HANDLE handle = ::CreateFileW(
      path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
      FILE_ATTRIBUTE_NORMAL | FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
  if (handle == INVALID_HANDLE_VALUE) return false;
  if (!IsRegularNonReparseHandle(handle)) {
    ::CloseHandle(handle);
    return false;
  }
  LARGE_INTEGER size = {};
  if (!::GetFileSizeEx(handle, &size) || size.QuadPart <= 0 ||
      static_cast<ULONGLONG>(size.QuadPart) > kMaxFileBytes) {
    ::CloseHandle(handle);
    return false;
  }
  std::string buffer(static_cast<size_t>(size.QuadPart), '\0');
  DWORD total_read = 0;
  while (total_read < buffer.size()) {
    DWORD chunk = 0;
    const DWORD want = static_cast<DWORD>(buffer.size() - total_read);
    if (!::ReadFile(handle, buffer.data() + total_read, want, &chunk,
                    nullptr) ||
        chunk == 0) {
      ::CloseHandle(handle);
      return false;
    }
    total_read += chunk;
  }
  ::CloseHandle(handle);
  if (buffer.size() >= 3 &&
      static_cast<unsigned char>(buffer[0]) == 0xEF &&
      static_cast<unsigned char>(buffer[1]) == 0xBB &&
      static_cast<unsigned char>(buffer[2]) == 0xBF) {
    buffer.erase(0, 3);
  }
  if (!IsValidUtf8(buffer)) return false;
  *out_text = std::move(buffer);
  return true;
}

bool WriteFileUtf8(const std::wstring& path, const std::string& contents) {
  if (contents.size() > kMaxFileBytes) return false;
  // Open without truncating first so a symlink/reparse point is never clobbered.
  HANDLE handle = ::CreateFileW(
      path.c_str(), GENERIC_WRITE, 0, nullptr, OPEN_ALWAYS,
      FILE_ATTRIBUTE_NORMAL | FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
  if (handle == INVALID_HANDLE_VALUE) return false;
  if (!IsRegularNonReparseHandle(handle)) {
    ::CloseHandle(handle);
    return false;
  }
  LARGE_INTEGER zero = {};
  if (!::SetFilePointerEx(handle, zero, nullptr, FILE_BEGIN) ||
      !::SetEndOfFile(handle)) {
    ::CloseHandle(handle);
    return false;
  }
  size_t total_written = 0;
  while (total_written < contents.size()) {
    DWORD written = 0;
    const DWORD want = static_cast<DWORD>(contents.size() - total_written);
    if (!::WriteFile(handle, contents.data() + total_written, want, &written,
                     nullptr) ||
        written == 0) {
      ::CloseHandle(handle);
      return false;
    }
    total_written += written;
  }
  ::FlushFileBuffers(handle);
  ::CloseHandle(handle);
  return true;
}

}  // namespace

SubscriptionFilesBridge::SubscriptionFilesBridge(
    flutter::BinaryMessenger* messenger, HWND hwnd)
    : state_(std::make_shared<SharedState>()) {
  state_->hwnd = hwnd;
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, kChannelName, &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleMethodCall(call, std::move(result));
  });
}

SubscriptionFilesBridge::~SubscriptionFilesBridge() {
  Dispose();
}

void SubscriptionFilesBridge::Dispose() {
  if (state_) {
    state_->alive.store(false);
    if (state_->hwnd != nullptr && ::IsWindow(state_->hwnd)) {
      ::EnableWindow(state_->hwnd, TRUE);
    }
    std::lock_guard<std::mutex> lock(state_->mutex);
    while (!state_->completed.empty()) {
      state_->completed.pop();
    }
  }
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_.reset();
  }
}

void SubscriptionFilesBridge::DrainCompleted() {
  if (!state_ || !state_->alive.load()) return;
  if (state_->hwnd != nullptr && ::IsWindow(state_->hwnd) &&
      !state_->busy.load()) {
    ::EnableWindow(state_->hwnd, TRUE);
  }
  std::queue<CompletedCall> local;
  {
    std::lock_guard<std::mutex> lock(state_->mutex);
    std::swap(local, state_->completed);
  }
  while (!local.empty()) {
    auto item = std::move(local.front());
    local.pop();
    if (item.result && item.deliver) {
      item.deliver(item.result.get());
    }
  }
}

void SubscriptionFilesBridge::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "pickSubscriptionFile") {
    bool expected = false;
    if (!state_->busy.compare_exchange_strong(expected, true)) {
      result->Success(flutter::EncodableValue());
      return;
    }
    if (state_->hwnd != nullptr && ::IsWindow(state_->hwnd)) {
      ::EnableWindow(state_->hwnd, FALSE);
    }
    auto state = state_;
    auto shared_result =
        std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>(
            std::move(result));
    std::thread([state, shared_result]() {
      std::vector<wchar_t> path_buf(kPathBufferChars, L'\0');
      OPENFILENAMEW ofn = {};
      ofn.lStructSize = sizeof(ofn);
      // Worker thread owns its own message queue; avoid cross-thread hwndOwner deadlock.
      ofn.hwndOwner = nullptr;
      ofn.lpstrFilter =
          L"Fetu & Text (*.fetu;*.txt;*.json)\0*.fetu;*.txt;*.json\0"
          L"All files (*.*)\0*.*\0";
      ofn.lpstrFile = path_buf.data();
      ofn.nMaxFile = static_cast<DWORD>(path_buf.size());
      ofn.Flags = OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR |
                  OFN_DONTADDTORECENT | OFN_EXPLORER;
      const BOOL picked = ::GetOpenFileNameW(&ofn);
      std::string contents;
      const bool valid = picked && ReadLimitedFileUtf8(path_buf.data(), &contents);
      state->busy.store(false);
      if (!state->alive.load()) return;
      CompletedCall done;
      done.deliver = [picked, valid, contents = std::move(contents)](
                         flutter::MethodResult<flutter::EncodableValue>* r) {
        if (!picked) {
          r->Success(flutter::EncodableValue());
        } else if (!valid) {
          r->Error("INVALID_FILE", "File is empty, too large, or not UTF-8");
        } else {
          r->Success(flutter::EncodableValue(contents));
        }
      };
      // Move raw pointer back into unique_ptr via wrapper lambda below.
      std::lock_guard<std::mutex> lock(state->mutex);
      CompletedCall wrapped;
      wrapped.result = nullptr;
      wrapped.deliver = [shared_result, deliver = std::move(done.deliver)](
                            flutter::MethodResult<flutter::EncodableValue>*) {
        deliver(shared_result.get());
      };
      state->completed.push(std::move(wrapped));
      if (state->hwnd != nullptr) {
        ::PostMessageW(state->hwnd, kSubscriptionFilesDoneMsg, 0, 0);
      }
    }).detach();
    return;
  }

  if (method == "saveSubscriptionFile") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (!args) {
      result->Success(flutter::EncodableValue("failed"));
      return;
    }
    const auto name_it = args->find(flutter::EncodableValue("fileName"));
    const auto body_it = args->find(flutter::EncodableValue("contents"));
    if (body_it == args->end()) {
      result->Success(flutter::EncodableValue("failed"));
      return;
    }
    const auto* body = std::get_if<std::string>(&body_it->second);
    if (!body || body->size() > kMaxFileBytes) {
      result->Success(flutter::EncodableValue("failed"));
      return;
    }
    std::wstring default_name = L"fetu-subscriptions.fetu";
    if (name_it != args->end()) {
      if (const auto* name_str = std::get_if<std::string>(&name_it->second)) {
        const std::wstring wide = Utf8ToWideStrict(*name_str);
        if (!wide.empty()) default_name = SanitizeFileName(wide);
      }
    }
    bool expected = false;
    if (!state_->busy.compare_exchange_strong(expected, true)) {
      result->Success(flutter::EncodableValue("cancelled"));
      return;
    }
    if (state_->hwnd != nullptr && ::IsWindow(state_->hwnd)) {
      ::EnableWindow(state_->hwnd, FALSE);
    }
    auto state = state_;
    std::string contents_copy = *body;
    auto shared_result =
        std::shared_ptr<flutter::MethodResult<flutter::EncodableValue>>(
            std::move(result));
    std::thread([state, shared_result, default_name = std::move(default_name),
                 contents_copy = std::move(contents_copy)]() {
      std::vector<wchar_t> path_buf(kPathBufferChars, L'\0');
      wcsncpy_s(path_buf.data(), path_buf.size(), default_name.c_str(),
                _TRUNCATE);
      OPENFILENAMEW ofn = {};
      ofn.lStructSize = sizeof(ofn);
      ofn.hwndOwner = nullptr;
      ofn.lpstrFilter =
          L"Fetu bundle (*.fetu)\0*.fetu\0All files (*.*)\0*.*\0";
      ofn.lpstrDefExt = L"fetu";
      ofn.lpstrFile = path_buf.data();
      ofn.nMaxFile = static_cast<DWORD>(path_buf.size());
      ofn.Flags = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST | OFN_NOCHANGEDIR |
                  OFN_DONTADDTORECENT | OFN_EXPLORER;
      const BOOL picked = ::GetSaveFileNameW(&ofn);
      const std::string status =
          !picked ? "cancelled"
                  : (WriteFileUtf8(path_buf.data(), contents_copy) ? "saved"
                                                                   : "failed");
      state->busy.store(false);
      if (!state->alive.load()) return;
      std::lock_guard<std::mutex> lock(state->mutex);
      CompletedCall wrapped;
      wrapped.result = nullptr;
      wrapped.deliver = [shared_result, status](
                            flutter::MethodResult<flutter::EncodableValue>*) {
        shared_result->Success(flutter::EncodableValue(status));
      };
      state->completed.push(std::move(wrapped));
      if (state->hwnd != nullptr) {
        ::PostMessageW(state->hwnd, kSubscriptionFilesDoneMsg, 0, 0);
      }
    }).detach();
    return;
  }

  result->NotImplemented();
}
