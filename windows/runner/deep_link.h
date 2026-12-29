#ifndef RUNNER_DEEP_LINK_H_
#define RUNNER_DEEP_LINK_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>
#include <vector>

// Ссылки `fetu://…` (добавление подписки с сайта, передача на ТВ) на Windows.
//
// Протокол тот же, что у Android: Dart вызывает `consumePendingDeepLink` при
// старте, а позже получает `onDeepLink` для ссылок, пришедших в уже
// запущенное приложение. Ссылка, пришедшая раньше Dart, ждёт в `pending_`.
namespace deep_link {

// Метка пакета WM_COPYDATA от второго запуска к первому («FETU»).
constexpr ULONG_PTR kCopyDataMagic = 0x46455455;

// Предел длины ссылки: подписки с длинным адресом укладываются с запасом.
constexpr size_t kMaxLinkBytes = 8192;

// Ссылка нашего приложения (`fetu://`, регистр схемы не важен).
bool IsFetuLink(const std::string& value);

// Первая ссылка `fetu://` среди аргументов командной строки или пустая строка.
std::string FindLink(const std::vector<std::string>& arguments);

// Ссылка из пакета WM_COPYDATA или пустая строка, если пакет чужой/некорректный.
std::string LinkFromCopyData(const COPYDATASTRUCT* data);

// Регистрирует `fetu://` для текущего пользователя (без прав администратора),
// если нет рабочей системной записи в HKLM. Удаляет устаревшую запись в HKCU,
// указывающую на несуществующий exe, и не дублирует живую запись в HKLM.
void RegisterProtocolForCurrentUser();

}  // namespace deep_link

class DeepLinkBridge {
 public:
  explicit DeepLinkBridge(flutter::BinaryMessenger* messenger);
  ~DeepLinkBridge() = default;

  DeepLinkBridge(const DeepLinkBridge&) = delete;
  DeepLinkBridge& operator=(const DeepLinkBridge&) = delete;

  // Передаёт ссылку Dart сразу или запоминает до его готовности.
  void Deliver(const std::string& link);

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::string pending_;
  bool dart_ready_ = false;
};

#endif  // RUNNER_DEEP_LINK_H_