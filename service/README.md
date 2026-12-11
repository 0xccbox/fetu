# Fetu system service

The Go service runs `sing-box` with system privileges and exposes a token-protected HTTP API on `127.0.0.1`. The Flutter app reads the random port and token from the OS-specific `service.json` file. The service passes the VPN configuration to `sing-box` through stdin.

## Windows

Для установки службы выберите установку Fetu для всех пользователей. Служба доступна учётной записи, от имени которой запущен мастер установки. Если для повышения прав введена другая учётная запись администратора, обычный пользователь не получит доступ к службе; при подключении Windows попросит права администратора.

Служба и ядро находятся в `%ProgramFiles%\FetuVpnService`, данные — в `%ProgramData%\FetuVpnService`. При обновлении создаётся защищённый каталог; служба доступна учётной записи, от имени которой запущен мастер установки. Старый `%ProgramData%\Fetu` не используется службой и не удаляется автоматически. Удаление Fetu, установленного для всех пользователей, останавливает и удаляет службу и её новые файлы. Служба один раз копирует локальные списки `.srs` в закрытый подкаталог `rulesets`. Ядро использует те же копии при проверке и запуске, а служба сверяет их хеши при восстановлении после сна и откате.

Для ручной установки из ZIP используйте доверенную копию скрипта из исходников Fetu. Сначала запустите его без повышения прав с `-Source <каталог service> -VerifyOnly -PublisherThumbprint <доверенный SHA-256 сертификата>`. Получите ожидаемый отпечаток независимо от проверяемого ZIP. После успешной проверки повторите команду в 64-битном PowerShell администратора без `-VerifyOnly` и при необходимости добавьте `-User 'ДОМЕН\пользователь'`. Для локальной сборки из доверенных исходников доступен явный параметр `-AllowUnsignedDevelopmentBuild`.

Kill Switch по умолчанию выключен. При ручном переключении служба применяет сетевые фильтры Windows к текущему туннелю. Sing-box применяет `strict_route` при создании нового интерфейса VPN. Фильтры активной блокировки действуют, пока работает служба Windows.

## Второе ядро shoes для Windows и Linux

Системная служба может запускать отдельное ядро shoes. На Windows это ядро по умолчанию (решение владельца 2026-12-10), sing-box остаётся запасным для узлов и правил, которые shoes не умеет; на остальных платформах по умолчанию sing-box. Сборка shoes закреплена на v0.3.8 и принимает профиль по stdin. Служба разрешает запуск только бинарника с контрольной суммой, записанной при сборке.

- **Windows 10 2004+ / Windows 11 x64.** Выполните `tools/build_windows_installer.ps1 -NoPrompt` — установщик сам возьмёт уже собранную пару «служба + shoes» или соберёт её через `tools/build_service.ps1 -Os windows -Arch amd64 -WithShoes`. В установщике выберите установку для всех пользователей. Пакет содержит официальную подписанную `wintun.dll` и её лицензию.
- **Linux.** На Linux-хосте с Rust, Go и PowerShell запустите `pwsh -File tools/build_service.ps1 -Os linux -Arch amd64 -WithShoes`. Установщик `tools/install_service_linux.sh` принимает каталог `service/dist/linux-amd64` с готовой парой службы и shoes. Для shoes нужны `ip`, `nft` и `systemd-resolved` со стандартным локальным DNS-адресом `127.0.0.53`.
- Ядро выбирается при подключении и не меняется до конца сессии: служба не умеет переключать ядро на лету. На Windows shoes применяется сам, если умеет все каналы узла и текущие правила; иначе вся сессия идёт на sing-box. Явный выбор в **Настройки → Для профи → Ядро туннеля** не подменяется. Для shoes нужен режим «Весь трафик» и отключённые правила раздельного туннелирования; защищённый DNS — только HTTPS или TLS, для собственного DNS с именем дополнительно нужен числовой IP подключения.
- Публичный установщик Windows v1.1.2 содержит shoes и Wintun. Собственная сборка без второго ядра — `tools/build_windows_installer.ps1 -NoShoes` (файл получит суффикс `-noshoes`, Windows останется на sing-box). Служба сообщает о поддержке shoes через `/v1/ping` после проверки комплекта.

Служба удерживает блокировку при падении процесса shoes. На Windows завершение всей системной службы снимает динамические правила. На Linux правила могут пережить её аварийную остановку. После рестарта службы приложение покажет состояние защиты. Штатное отключение в Fetu и удаление Linux-службы освобождают принадлежащие ей правила.

## Linux Mint deployment

The service and core must be installed together in a root-owned directory. The commands below target Linux Mint x86-64; use the matching Go architecture and `sing-box` release for a different guest architecture.

### Build on Windows

From the repository root in PowerShell:

```powershell
.\tools\build_service.ps1 -Os linux -Arch amd64
```

This creates `service/dist/linux-amd64/fetu-service`. The script does not download a Linux core. Put the official Linux x86-64 `sing-box` executable at `service/dist/linux-amd64/core/sing-box` before transferring the directory to Mint.

To inspect the VM architecture on Mint:

```sh
uname -m
```

`x86_64` maps to `amd64`; `aarch64` maps to `arm64` and requires rebuilding with `-Arch arm64` and using the matching core.

### Transfer files to the guest

Use one of these methods:

- An existing VirtualBox shared folder, if Guest Additions are installed.
- SSH/SCP to the guest, if `openssh-server` is installed and the VM is reachable.
- A mounted ISO or removable drive.

The directory to transfer is `service/dist/linux-amd64/`, including the `core/` subdirectory. Do not make the service or core writable by an unprivileged user.

### Install and start

On Mint, from the transferred directory:

```sh
sudo install -d -o root -g root -m 0755 /opt/fetu/core
sudo install -o root -g root -m 0755 fetu-service /opt/fetu/fetu-service
sudo install -o root -g root -m 0755 core/sing-box /opt/fetu/core/sing-box
MINT_USER=$(id -un)
sudo /opt/fetu/fetu-service install "$MINT_USER"
sudo /opt/fetu/fetu-service start
```

If `$SUDO_USER` is empty, run `sudo /opt/fetu/fetu-service install <mint-user>` with the actual Linux login name. The named user receives read access to `/var/lib/fetu/service.json`; root owns the service binary, core, and data directory. The service manager starts the daemon and binds its API only to loopback.

Check service state with the service manager or:

```sh
systemctl list-units --type=service | grep -i fetu
sudo /opt/fetu/fetu-service stop
sudo /opt/fetu/fetu-service start
```

The app must run inside the same Linux guest to read `/var/lib/fetu/service.json` and reach `127.0.0.1`. A Flutter app running on the Windows host cannot use the guest's loopback API directly. The service does not expose its token/API to the LAN.

### Remove

```sh
sudo /opt/fetu/fetu-service stop
sudo /opt/fetu/fetu-service uninstall
```

After uninstall, remove `/opt/fetu` and `/var/lib/fetu` manually if no longer needed. Uninstalling the service does not remove user data automatically.

## API

The service chooses an ephemeral loopback port on each start. The generated `/var/lib/fetu/service.json` contains `port`, `token`, and protocol `version`; do not share it. Every request requires `Authorization: Bearer <token>` and an accepted loopback `Host` header. Browser-origin requests are rejected.

- `GET /v1/ping`: protocol version and core availability.
- `GET /v1/state`: connection state and traffic totals.
- `POST /v1/connect`: start the core with `{"config": ...}`.
- `POST /v1/reload`: replace the active config.
- `POST /v1/disconnect`: stop the core.

## Verification status

Cross-compilation only proves the service binary builds. A live Linux Mint test additionally requires installing the matching `sing-box` core, installing the service as root, and running the Flutter client inside the guest. Windows host integration does not validate Linux TUN privileges, systemd, routing, or DNS behavior.
