# AUR-пакет `fetu-bin`

Пакет для Arch Linux: ставит готовую сборку Fetu (приложение, службу VPN, ядро `sing-box`, ярлык меню и рабочего стола).

## Установка пользователем

```bash
yay -S fetu-bin
# или
paru -S fetu-bin
```

Без AUR-помощника: скачать `fetu-<версия>-1-x86_64.pkg.tar.zst` со страницы релиза и установить `sudo pacman -U файл.pkg.tar.zst`.

## Как опубликовать в AUR

1. Зарегистрироваться на https://aur.archlinux.org и в **My Account → SSH Public Key** добавить публичный ключ (`~/.ssh/id_ed25519.pub`).
2. Для локальной публикации из этой папки:

```bash
bash tools/linux_packaging/publish_aur.sh \
  --dir packaging/linux/aur \
  --key ~/.ssh/id_ed25519
```

3. Для автоматической публикации из GitHub Actions: добавить приватный ключ (без пароля) в секрет репозитория `AUR_SSH_PRIVATE_KEY` (Settings → Secrets and variables → Actions → New repository secret). После этого новые релизы сами обновляют `fetu-bin` в AUR; для публикации текущего релиза можно запустить workflow **Publish AUR package** вручную.

## Обновление рецепта под новый релиз

```bash
bash tools/linux_packaging/update_aur.sh \
  --version 1.5.5 --tag v1.5.5 \
  --package release-assets/fetu-1.5.5-1-x86_64.pkg.tar.zst \
  --license LICENSE --out packaging/linux/aur
```

PKGBUILD использует готовый пакет `fetu-<версия>-1-x86_64.pkg.tar.zst` из GitHub Releases и лицензию GPL-3.0-or-later; зависимости `gtk3`, `libsecret`, `nftables` ставятся через pacman.
