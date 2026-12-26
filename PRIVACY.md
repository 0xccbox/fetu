# Политика конфиденциальности Fetu / Privacy Policy

_Обновлено 26 декабря 2026 года / Last updated 26 December 2026._

Издатель Fetu / Fetu publisher: **Valeev Renat**.

## Что делает Fetu

Fetu подключает ваше устройство к VPN-серверу из добавленной вами подписки или ваучера. На Android приложение использует системную службу VPN, чтобы направлять через этот сервер трафик, который проходит через VPN по вашим настройкам. Приложение не отправляет разработчику историю посещений или содержимое трафика и не отправляет ему диагностические отчёты автоматически.

VPN-сервер видит IP-адрес, с которого вы подключаетесь, и обрабатывает проходящий через него трафик. То, какие данные провайдер сохраняет, как долго он хранит их и как их удалить, определяется правилами этого провайдера.

## Данные на устройстве

- Fetu сохраняет данные подписки, включая ключи доступа, в защищённом хранилище приложения. Там же хранится случайный идентификатор установки. Он создаётся приложением и не берётся из серийного номера устройства или аккаунта.
- Если вы включаете PIN-код для входа, Fetu хранит в защищённом хранилище только его солёный хеш. Сам PIN не сохраняется и никуда не отправляется.
- Fetu хранит настройки, правила подключения и подтверждения пояснений о данных. Для восстановления соединения и выбора сервера приложение запоминает на устройстве результаты прошлых подключений. Если системе доступно имя сети Wi‑Fi, приложение может использовать его на устройстве для отображения сети и вычисления её локального идентификатора.
- На Android Fetu получает у системы список доступных приложений и их значки, когда вы выбираете, какие приложения должны работать через VPN или напрямую. Этот список используется на устройстве. Камера используется при открытии сканера QR-кодов. Fetu обрабатывает распознанную строку, например ссылку подписки, и не отправляет кадры камеры.

## Какие запросы отправляет приложение

- **Загрузка подписки.** При добавлении подписки по ссылке и её последующих обновлениях, в том числе автоматических, Fetu обращается к серверу подписки. В ссылке может быть ключ доступа. Вместе с запросом Fetu отправляет случайный идентификатор установки, название и, если доступна, версию операционной системы. Эти данные помогают провайдеру выдавать совместимую подписку и учитывать установки при ограничении числа устройств. Автообновление можно отключить в настройках.
- **Функции провайдера.** Если подписка поддерживает рекомендации серверов, при запросе рекомендации Fetu может сообщить провайдеру сведения о серверах из подписки, результаты замеров задержки, тип сети (например, Wi‑Fi), платформу и версию приложения. При использовании кабинета провайдера Fetu передаёт ему ключ авторизации и данные, нужные для выбранного действия, например название или идентификатор устройства.
- **Работа сети.** Fetu обращается к серверам провайдера и внешним сервисам, чтобы проверять связь, измерять задержку и обнаруживать страницы входа в публичную сеть Wi‑Fi. Некоторые проверки выполняются через обычный HTTP или на физической сети вне туннеля. Для проверки выходного IP-адреса Fetu может обращаться к Cloudflare через VPN. DNS-сервис (служба, которая находит IP-адрес по имени сайта) получает запросы на поиск адресов в соответствии с настройками подключения. Fetu также загружает списки правил с адресов, заданных в подписке. Сборка из Google Play открывает страницу приложения в магазине. В других сборках ручная и периодическая фоновая проверка обновлений (успешная — не чаще раза в сутки; при сбое сети возможен повтор не чаще раза в час или при перезапуске) обращаются к GitHub и CDN jsDelivr (подписанный список файлов релиза). Получатель сетевого запроса видит IP-адрес, с которого пришёл запрос.
- **Передача подписки на телевизор.** Если вы отправляете ссылку через Fetu, она передаётся в зашифрованном виде по локальной сети на выбранное устройство.
- **Диагностика.** Отчёт формируется на устройстве и может содержать версию приложения, платформу, тип сети, состояние и скорость подключения, коды ошибок и число серверов. Если вы нажимаете «Поделиться», отчёт получает выбранное вами приложение или получатель.

## Хранение и удаление

Сохранённая подписка остаётся на устройстве, пока вы не удалите её в Fetu или не очистите данные приложения. На Android можно удалить локальные данные Fetu, включая настройки и идентификатор установки, через системную функцию «Очистить данные» или при удалении приложения. Чтобы узнать, какие сведения остались у провайдера, или запросить их удаление, обратитесь к нему.

Приложение не предназначено для детей младше 13 лет.

## Связь с проектом

По вопросам обработки или удаления данных откройте обращение в [Issues проекта](https://github.com/0xccbox/fetu/issues). Опишите запрос без ключей, ссылок подписок и персональных данных.

Общие вопросы о Fetu можно задать в [обсуждениях проекта](https://github.com/0xccbox/fetu/discussions). Это публичная площадка. Не публикуйте там ключи, ссылки подписок или персональные данные.

---

## English version

### What Fetu does

Fetu connects your device to a VPN server from a subscription or voucher you add. On Android, the app uses the system VPN service to route the traffic covered by your VPN settings through that server. The app does not send your browsing history or traffic contents to the developer and does not automatically send diagnostic reports to the developer.

The VPN server sees the IP address you connect from and handles the traffic that passes through it. The VPN provider’s own rules determine what it keeps, how long it keeps it, and how to request deletion.

### Data on your device

- Fetu saves subscription data, including access credentials, in the app’s secure storage. It also stores a random installation ID there. The app generates the ID independently of your device serial number or account.
- If you enable an entry PIN, Fetu stores only its salted hash in secure storage. The PIN itself is never saved or sent anywhere.
- Fetu stores your settings, connection rules, and acknowledgments of the data disclosures. It remembers past connection results on your device to help reconnect and choose a server. If the operating system makes the Wi‑Fi network name available, the app may use it on the device to display the network and compute a local identifier for it.
- On Android, Fetu reads the list of apps visible to it and their icons when you choose which apps should use the VPN or connect directly. This list is used on the device. Fetu uses the camera when you open the QR scanner. The app processes the scanned text, such as a subscription link, and does not send the camera frames.

### Requests the app sends

- **Loading subscriptions.** When you add a subscription from a link and when the app refreshes it, including automatic refreshes, Fetu contacts the subscription server. The link can contain an access credential. Fetu sends a random installation ID, the operating system name, and its version when available. This helps the provider deliver a compatible subscription and count installations if it limits the number of devices. You can turn off automatic subscription refreshes in settings.
- **Provider features.** If the subscription supports server recommendations, Fetu may send the provider details about servers from the subscription, latency measurements, the network type (such as Wi‑Fi), the platform and the app version when requesting a recommendation. When you use the provider dashboard, Fetu sends the provider an authorization credential and the information needed for your chosen action, such as a device name or ID.
- **Network features.** Fetu connects to provider servers and external services to check connectivity, measure latency, and detect public Wi‑Fi sign-in pages. Some checks use plain HTTP or the physical network outside the tunnel. Fetu may contact Cloudflare through the VPN to check the VPN’s public IP address. The DNS service (which looks up IP addresses for domain names) receives lookups according to your connection settings. Fetu also downloads rule lists from addresses supplied in the subscription. The Google Play build opens the app’s store listing. In other builds, manual and periodic background update checks (at most once per day after a successful check; on network failure, retries may occur at most once per hour or on app restart) contact GitHub and the jsDelivr CDN (a signed list of release files). Each network request recipient can see the IP address the request came from.
- **Sending a subscription to a TV.** If you use Fetu to send a link, the app encrypts it and sends it over your local network to the device you choose.
- **Diagnostics.** The app creates the report on your device. It may include the app version, platform, network type, connection status, speeds, error codes, and number of servers. If you tap Share, the app or recipient you choose receives the report.

### Retention and deletion

A saved subscription remains on the device until you remove it in Fetu or clear the app’s data. On Android, you can remove Fetu’s local data, including settings and the installation ID, by using the system’s Clear storage option or uninstalling the app. To find out what your provider retains or to request deletion of information it holds, contact the provider.

The app is not intended for children under 13.

### Contact the project

For questions about your data or to request deletion, open an issue in the [project Issues](https://github.com/0xccbox/fetu/issues). Keep keys, subscription links and personal data out of the request.

You can ask general questions about Fetu in the [project discussions](https://github.com/0xccbox/fetu/discussions). This is a public forum. Do not post access credentials, subscription links, or personal information there.
