<div align="center">

# Fetu

Клиент с открытым кодом для подписок sing-box: Android, Android TV, Windows, Linux и macOS.

[English](README.md) · **Русский** · [API провайдеров](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md)

[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![Релиз](https://img.shields.io/github/v/release/0xccbox/fetu?label=%D1%80%D0%B5%D0%BB%D0%B8%D0%B7&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Лицензия](https://img.shields.io/badge/%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F-GPLv3-blue)](LICENSE)

</div>

## Что это

Fetu — клиентское приложение. Оно не предоставляет серверы, подписки и оплату: доступ и биллинг обеспечивает ваш VPN-провайдер. Приложение подключается к ссылке-подписке или конфигурации, которая у вас уже есть от провайдера, и исполняет её на ядре **[sing-box-lx](https://github.com/Leadaxe/sing-box-lx) v1.14.9-lx.56**.

Проект — технический клиент с открытым кодом (GPLv3). Вопросы и обсуждения: [Discussions](https://github.com/0xccbox/fetu/discussions) и [Issues](https://github.com/0xccbox/fetu/issues). Ссылки подписок и ключи не публикуйте.

## Установка

Сборки публикуются на странице [Releases](https://github.com/0xccbox/fetu/releases/latest).

| Платформа | Требования |
| --- | --- |
| Android | 7.0+ (телефон, планшет, Android TV), ARM64 |
| Windows | 10 / 11 (x64), установщик или portable ZIP |
| Linux | x64 (Mint / Ubuntu, GTK 3) |
| macOS | 10.15+ (Apple Silicon), сборка без подписи |

Примечания:

- Для установки APK нужно разрешить установку из неизвестных источников — это обычное требование для сборок вне магазина.
- Portable ZIP для Windows нужно распаковать целиком перед запуском `fetu.exe`.
- Автообновления на Android можно вести через [Obtainium](https://github.com/ImranR98/Obtainium) (`https://github.com/0xccbox/fetu`) или [Komi Store](https://github.com/komi-store/komi-store).
- У каждого файла релиза есть контрольная сумма `.sha256`. Android-сборки подписаны постоянным ключом, SHA-256 сертификата:
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`

## Возможности

Технический обзор; полное описание — в [PROVIDERS_API.md](PROVIDERS_API.md).

- Форматы подписок: URI-списки, `sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, Base64; каналы одного сервера группируются автоматически.
- Протоколы: VLESS Reality, VMess, Shadowsocks, Hysteria 2, TUIC, AmneziaWG, AnyTLS, NaiveProxy, ShadowTLS, WireGuard, XHTTP, Vision, TLS Fragment.
- Выбор сервера по измеренной задержке и качеству канала; переключение между протоколами одного сервера без обрыва сессии.
- Kill Switch, блокировка WebRTC/STUN, шифрованный DNS (DoH / DoT / DoQ), раздельное туннелирование и правила маршрутизации.
- Оформление и объявления провайдера через Fetu Subscription JSON v2; передача подписки на Android TV по QR-коду.
- Языки интерфейса: RU / EN; тёмная и светлая темы.
- Статус платформ: Android, Android TV, Windows, Linux и macOS доступны; iOS в разработке.

## Провайдерам и разработчикам

Fetu работает без настройки с подписками панелей 3x-UI, S-UI и Marzban, а расширенный контракт — **[Fetu Subscription JSON v2](PROVIDERS_API.md)** — даёт плитки дашборда, объявления, оформление, подсказки автоподбора, каскады резервирования и подписанные наборы правил `.srs`.

- **[API провайдеров](PROVIDERS_API.md)** — полная спецификация.
- **[Remnawave: подключение одной командой](PROVIDERS_REMNAWAVE.md)** — добавляет карточку Fetu и правило в панель Remnawave 3.x:

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
```

Поддерживаются `--dry-run` (показать план, ничего не менять) и `--remove` (откатить). Скрипт сохраняет резервную копию прежних настроек в `/root/fetu-remnawave-backup-<дата>.json`.

## Сборка из исходников

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

Документация: [API провайдеров](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Безопасность](SECURITY.md) · [Условия](TERMS.md) · [Конфиденциальность](PRIVACY.md).

## Форки и вклад

Форк — это ваша версия проекта. При её распространении [GPLv3](LICENSE#L208) требует сохранять уведомления об авторстве и лицензиях и указывать изменения и их дату. Если публикуете установочный файл, предоставьте соответствующий исходный код по правилам [раздела 6 GPLv3](LICENSE#L245). У сторонних компонентов есть собственные условия, в том числе у [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

Для самостоятельной сборки просим выбрать своё название и логотип и обозначить происхождение, например «на основе Fetu». Путь-реквесты приветствуются.

<div align="center">

Лицензия GPLv3 · см. [LICENSE](LICENSE)

</div>
