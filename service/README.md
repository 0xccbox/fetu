# Fetu system service

The Go service runs **`Leadaxe/sing-box-lx` (`v1.14.9-lx.56`)** with system privileges and exposes a token-protected HTTP API on `127.0.0.1`. The Flutter app reads the random port and token from the OS-specific `service.json` file. The service passes the VPN configuration to `sing-box-lx` through stdin.

## Windows

Для установки службы выберите установку Fetu для всех пользователей. Служба доступна учётной записи, от имени которой запущен мастер установки. Если для повышения прав введена другая учётная запись администратора, обычный пользователь не получит доступ к службе; при подключении Windows попросит права администратора.

Служба и ядро находятся в `%ProgramFiles%\FetuVpnService`, данные — в `%ProgramData%\FetuVpnService`. При обновлении создаётся защищённый каталог; служба доступна учётной записи, от имени которой запущен мастер установки. Старый `%ProgramData%\Fetu` не используется службой и не удаляется автоматически. Удаление Fetu, установленного для всех пользователей, останавливает и удаляет службу и её новые файлы. Служба один раз копирует локальные списки `.srs` в закрытый подкаталог `rulesets`. Ядро использует те же копии при проверке и запуске, а служба сверяет их хеши при восстановлении после сна и откате.

Для ручной установки из ZIP используйте доверенную копию скрипта из исходников Fetu. Сначала запустите его без повышения прав с `-Source <каталог service> -VerifyOnly -PublisherThumbprint <доверенный SHA-256 сертификата>`. Получите ожидаемый отпечаток независимо от проверяемого ZIP. После успешной проверки повторите команду в 64-битном PowerShell администратора без `-VerifyOnly` и при необходимости добавьте `-User 'ДОМЕН\пользователь'`. Для локальной сборки из доверенных исходников доступен явный параметр `-AllowUnsignedDevelopmentBuild`.

Kill Switch по умолчанию выключен. При ручном переключении служба применяет сетевые фильтры Windows к текущему туннелю. `sing-box-lx` применяет `strict_route` при создании нового интерфейса VPN. Фильтры активной блокировки действуют, пока работает служба Windows.

## Linux Mint deployment

The service and core must be installed together in a root-owned directory. The commands below target Linux Mint x86-64; use the matching Go architecture and `Leadaxe/sing-box-lx v1.14.9-lx.56` release for a different guest architecture.

### Build on Windows

From the repository root in PowerShell:

```powershell
.\tools\build_service.ps1 -Os linux -Arch amd64
```

This creates `service/dist/linux-amd64/fetu-service`. The script does not download a Linux core. Put the official Linux x86-64 `Leadaxe/sing-box-lx` (`v1.14.9-lx.56`) `sing-box` executable at `service/dist/linux-amd64/core/sing-box` before transferring the directory to Mint.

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

Cross-compilation only proves the service binary builds. A live Linux Mint test additionally requires installing the matching `sing-box-lx` core, installing the service as root, and running the Flutter client inside the guest. Windows host integration does not validate Linux TUN privileges, systemd, routing, or DNS behavior.
