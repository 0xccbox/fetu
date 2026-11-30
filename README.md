# Fetu

Минималистичный кроссплатформенный VPN-клиент на Flutter. Подключение к серверам по ссылке-подписке от вашего провайдера — одной кнопкой.

[![Flutter](https://img.shields.io/badge/Flutter-3.24%2B-blue?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.5%2B-blue?logo=dart)](https://dart.dev)
[![sing-box](https://img.shields.io/badge/sing--box-1.12-orange)](https://sing-box.sagernet.org/)

## Возможности

- **Простой интерфейс** — одна кнопка подключения и базовые метрики: скорость, трафик, время сессии.
- **Умный выбор сервера** — рекомендация по ответу провайдера и локальным замерам, а не только по пингу.
- **Несколько протоколов** — Hysteria 2, VLESS Reality, NaiveProxy, Mieru, Shadowsocks.
- **Автоматическое переключение** — при сбое протокола или сервера клиент сам переходит на резервный.
- **Раздельное туннелирование** — выбор приложений и сайтов, которые идут мимо VPN.
- **Тёмная и светлая темы**, русский и английский языки.
- **Два режима интерфейса** — простой и расширенный.

## Установка и запуск

Для сборки приложения Android: Flutter 3.24+, JDK 17 (`JAVA_HOME`), Android SDK Platform 36 и Build Tools 36.0.0. Минимальная версия Android на телефоне — 7.0 (API 24).

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
flutter run
```

### Сборка VPN-ядра Android

Для сборки приложения нужен `android/app/libs/libbox.aar`; его нет в Git. На Windows [build_android_libbox.ps1](tools/build_android_libbox.ps1) собирает `sing-box` 1.12.12 из фиксированного коммита и проверяет выравнивание 16 КБ для телефона ARM64 и эмулятора x64. Нужны Git, Go 1.27.4 x64, JDK 17 (`JAVA_HOME`), Android SDK Platform 34 и NDK 26.3.11579264. Для первого запуска понадобятся доступ к модулям Go или заполненный локальный кэш.

```powershell
git clone --depth 1 --branch v1.12.12 https://github.com/SagerNet/sing-box.git "$env:TEMP\fetu-sing-box"
.\tools\build_android_libbox.ps1 -SourceRepository "$env:TEMP\fetu-sing-box"
```

Скрипт печатает путь к проверенной библиотеке в `local-artifacts/android/` и её контрольную сумму. Очистка Flutter не удаляет эту папку. Чтобы собрать APK с выбранной библиотекой, не заменяя штатную, укажите путь к файлу через переменную окружения `FETU_ANDROID_LIBBOX`:

```powershell
$env:FETU_ANDROID_LIBBOX = '<путь к полученному libbox-….aar>'
flutter build apk --debug --target-platform android-arm64,android-x64
Remove-Item Env:FETU_ANDROID_LIBBOX
```

Относительный путь считается от корня проекта. Без переменной используется штатная библиотека. Храните нужный AAR в `local-artifacts/android/`, а не в `build/`. Проверка библиотеки не заменяет проверку готового пакета и запуск на устройстве.

### Релизная сборка Android

Отладочный APK можно собрать без ключа (`flutter build apk --debug`). Для пакета Google Play создайте локальный `android/key.properties` со следующими полями:

```properties
storeFile=/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Относительный путь `storeFile` считается от папки `android/`. На Windows используйте `/` в пути. Не добавляйте в Git этот файл и сам ключ.

Для выпуска укажите проверенный AAR с поддержкой 16 КБ через `FETU_ANDROID_LIBBOX`, если он не установлен как штатный. Gradle проверяет библиотеку ARM64 перед сборкой релиза и отклоняет старое ядро с выравниванием 4 КБ. Затем запустите [build_release.ps1](tools/build_release.ps1) без параметров: он запускает автоматические проверки и собирает подписанный AAB для ARM64. Параметр `-Universal` собирает отладочный APK для ARM64 и x64, без подписи для магазина. Подпись и успешная сборка не заменяют проверку пакета и запуск на устройстве.

## Как пользоваться

1. Получите ссылку-подписку у вашего провайдера.
2. Вставьте её в приложении.
3. Нажмите «Подключить».

## Платформы

- **Android** — основная платформа.
- **Windows, iOS** — в разработке.

## Лицензия

Двойная лицензия: GPL v3 для некоммерческого использования, коммерческая — для white-label и закрытых форков.

## Контакты

Вопросы и ошибки — в [Issues](https://github.com/0xccbox/fetu/issues).
