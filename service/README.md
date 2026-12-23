# Fetu system service

The Go service runs **`Leadaxe/sing-box-lx` (`v1.14.10-lx.60`)** with system privileges and exposes a token-protected HTTP API on `127.0.0.1`. The Flutter app reads the random port and token from the OS-specific `service.json` file. The service passes the VPN configuration to `sing-box-lx` through stdin.

## Windows

Для установки службы выберите установку Fetu для всех пользователей. Служба доступна учётной записи, от имени которой запущен мастер установки. Если для повышения прав введена другая учётная запись администратора, обычный пользователь не получит доступ к службе; при подключении Windows попросит права администратора.

Служба и ядро находятся в `%ProgramFiles%\FetuVpnService`, данные — в `%ProgramData%\FetuVpnService`. При обновлении создаётся защищённый каталог; служба доступна учётной записи, от имени которой запущен мастер установки. Старый `%ProgramData%\Fetu` не используется службой и не удаляется автоматически. Удаление Fetu, установленного для всех пользователей, останавливает и удаляет службу и её новые файлы. Служба один раз копирует локальные списки `.srs` в закрытый подкаталог `rulesets`. Ядро использует те же копии при проверке и запуске, а служба сверяет их хеши при восстановлении после сна и откате.

Для ручной установки из ZIP используйте доверенную копию скрипта из исходников Fetu. Сначала запустите его без повышения прав с `-Source <каталог service> -VerifyOnly -PublisherThumbprint <доверенный SHA-256 сертификата>`. Получите ожидаемый отпечаток независимо от проверяемого ZIP. После успешной проверки повторите команду в 64-битном PowerShell администратора без `-VerifyOnly` и при необходимости добавьте `-User 'ДОМЕН\пользователь'`. Для локальной сборки из доверенных исходников доступен явный параметр `-AllowUnsignedDevelopmentBuild`.

Kill Switch по умолчанию выключен. При ручном переключении служба применяет сетевые фильтры Windows к текущему туннелю. `sing-box-lx` применяет `strict_route` при создании нового интерфейса VPN. Фильтры активной блокировки действуют, пока работает служба Windows.

## Linux Mint deployment

The service and core must be installed together in a root-owned directory. The commands below target Linux Mint x86-64; use the matching Go architecture and `Leadaxe/sing-box-lx v1.14.10-lx.60` release for a different guest architecture.

### Build on Windows

From the repository root in PowerShell:

```powershell
.\tools\build_service.ps1 -Os linux -Arch amd64
```

This creates `service/dist/linux-amd64/fetu-service`. The script does not download a Linux core. Put the official Linux x86-64 `Leadaxe/sing-box-lx` (`v1.14.10-lx.60`) `sing-box` executable at `service/dist/linux-amd64/core/sing-box` before transferring the directory to Mint.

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

Kill Switch по умолчанию выключен. При включении служба ставит правила `nftables` (таблица `inet fetu`, цепочка `output`): разрешены loopback, интерфейс TUN, трафик root (служба и ядро), DHCP и link-local; при обходе LAN — частные подсети; остальное исходящее блокируется. Батч применяется атомарно через `nft -f -`. Устаревшая таблица очищается при старте службы, штатном отключении и в скриптах установки/удаления. Требуется утилита `nft` (пакет `nftables`, есть в Linux Mint по умолчанию); без неё `Kill Switch` показывается недоступным.

## macOS

Установка (нужны права root):

```sh
sudo ./install_service_macos.sh "$PWD/service" "$USER"
```

Скрипт копирует службу и ядро в `/Library/Application Support/FetuService`, регистрирует launchd-демон и идемпотентно добавляет строку `anchor "com.fetu.killswitch"` в `/etc/pf.conf` (резервная копия — `/etc/pf.conf.fetu-backup`). Удаление: `sudo ./uninstall_service_macos.sh` — он снимает правила якоря и убирает строку из `pf.conf`.

Kill Switch на macOS использует `pf`: правила пишутся в anchor `com.fetu.killswitch` (loopback, TUN, root, DHCP, link-local, LAN при обходе; финальный `block drop out quick all`). Служба проверяет, что основной ruleset ссылается на anchor, и включает `pf`, если он был выключен; при disarm правила якоря очищаются. Если ссылки на anchor в `pf.conf` нет, включение Kill Switch честно завершается ошибкой, а не тихой незащищённостью.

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

Cross-compilation and unit tests of the nft/pf rule generators cover syntax-level regressions, but a live Linux Mint/macOS test is still required: install the matching `sing-box-lx` core, install the service as root, run the Flutter client inside the OS and check connect, Kill Switch (traffic blocked after core crash, DHCP/LAN behavior), reload and uninstall. Windows host integration does not validate Linux TUN privileges, systemd, pf, routing, or DNS behavior.
