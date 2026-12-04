# Установка NixOS 26.11

Ручная установка на x86_64 в режиме UEFI. Подходит для отдельного диска и для установки рядом с другой ОС в свободную область GPT. Команды рассчитаны на Bash. Имена LUKS и LVM взяты из [примера NixOS Wiki](https://wiki.nixos.org/wiki/Full_Disk_Encryption#LVM_on_LUKS). Для параметров загрузки используется имя `cryptroot` из конфигурации initrd в этом примере.

| Назначение | Устройство или имя | Размер |
|---|---|---|
| ESP для `/boot` | Раздел типа EFI System, FAT32 | 1 ГиБ |
| Контейнер LUKS2 | Раздел типа Linux LUKS, маппер `cryptroot` | Выделенная область за вычетом ESP |
| Группа LVM | `vg` | Внутри LUKS |
| LV для гибернации | `/dev/vg/swap` | По объёму RAM и доступному месту |
| Основной LV с Btrfs | `/dev/vg/root` | Остаток LVM |
| Подтома Btrfs | `root`, `home`, `nix` | Для `/`, `/home`, `/nix` |

## 1. Скачать и сверить ISO

Выбери **Minimal, 64-bit Intel/AMD**. Возьми прямую ссылку на конкретный ISO и его SHA-256 с одной страницы релиза. Приглашение `read` принимает ссылку и 64 символа хеша. [Загрузка NixOS](https://nixos.org/download/#nixos-iso) · [Каталог релизов](https://releases.nixos.org/?prefix=nixos/26.11/)

```bash
read -r -p 'URL конкретного ISO: ' iso_url
read -r -p 'SHA-256 для этого ISO: ' sha256
iso=$(basename -- "$iso_url")
curl -fL --output "$iso" -- "$iso_url" &&
  printf '%s  %s\n' "$sha256" "$iso" | sha256sum --strict --check -
```

Переходи к записи после сообщения `OK`.

## 2. Записать ISO на USB

Подключи флешку и сверь модель, размер и серийный номер. Здесь нужен **диск целиком**, например `/dev/sdb`. Размонтируй его смонтированные разделы. Команда `dd` перезапишет содержимое выбранной флешки. [Руководство NixOS по USB](https://nixos.org/manual/nixos/stable/#sec-booting-from-usb)

```bash
lsblk -d -o PATH,SIZE,MODEL,SERIAL,TRAN
read -r -p 'Устройство флешки целиком: ' usb
lsblk -o PATH,SIZE,TYPE,MOUNTPOINTS -- "$usb"
```

```bash
sudo dd if="$iso" of="$usb" bs=4M status=progress conv=fdatasync &&
  sudo cmp -n "$(stat -c %s -- "$iso")" -- "$iso" "$usb"
```

Совпадение `cmp` возвращает без вывода. Перезагрузи компьютер через меню UEFI и выбери флешку. Secure Boot для этой конфигурации выключен.

## 3. Проверить UEFI, сеть и свободное место

В live-системе открой root-оболочку. Если каталог `efivars` отсутствует или `efibootmgr` сообщает, что переменные EFI недоступны, загрузи флешку в режиме UEFI.

```bash
sudo -i
test -d /sys/firmware/efi/efivars
efibootmgr -v
fdisk -l
lsblk -o PATH,SIZE,MODEL,SERIAL,TYPE,FSTYPE,MOUNTPOINTS
```

При установке рядом с другой ОС полностью выключи её, завершив гибернацию, если она была активна. Перед изменением GPT сохрани её данные и файлы ESP, запиши `BootOrder` и номера существующих записей UEFI.

Для проводного подключения DHCP обычно уже настроил сеть. Для WPA-PSK на минимальном ISO открой `wpa_cli`. Используй номер, возвращённый `add_network`. [Руководство NixOS по Wi-Fi](https://nixos.org/manual/nixos/stable/#sec-wireless)

```text
scan
scan_results
add_network
set_network 0 ssid "ИМЯ_СЕТИ"
set_network 0 psk "ПАРОЛЬ_СЕТИ"
enable_network 0
select_network 0
quit
```

```bash
ip -brief address
ip route
getent hosts cache.nixos.org
```

Выбери внутренний диск целиком. Для установки рядом с другой ОС проверь **нераспределённое место GPT**. Если его нет, остановись: безопасное уменьшение раздела зависит от его файловой системы и шифрования. На новом пустом диске GPT можно создать на следующем шаге. [Руководство util-linux](https://man7.org/linux/man-pages/man8/sfdisk.8.html)

```bash
read -r -p 'Внутренний диск целиком, например /dev/nvme0n1: ' disk
fdisk -l "$disk"
sfdisk --list-free "$disk"
lsblk -o PATH,SIZE,FSTYPE,MOUNTPOINTS -- "$disk"
free -h
```

Если на диске уже есть таблица разделов, сохрани вывод `sfdisk --dump "$disk"` на отдельном носителе. Для swap с гибернацией отправная точка — объём RAM, округлённый вверх. В этой же области должны поместиться ESP и Btrfs.

## 4. Создать разделы в fdisk

```bash
fdisk "$disk"
```

1. `p` — зафиксируй номера и границы имеющихся разделов. Команда `g` нужна только на пустом диске или когда ты сознательно отдаёшь выбранный диск целиком NixOS. Она создаёт новую GPT. Для установки рядом используй существующую GPT.
2. `F` — проверь границы свободного промежутка.
3. `n` — создай ESP в этом промежутке. Размер `+1G`. Командой `t` назначь новому разделу тип **EFI System**.
4. `n` — создай раздел LUKS в оставшейся выделенной области. Если часть свободного места хочешь оставить, явно укажи размер через `+…G` или последний сектор. Командой `t` назначь тип **Linux LUKS**. `L` показывает список типов.
5. `p` — сравни границы всех старых разделов с первой распечаткой. При расхождениях выходи через `q`. Если всё верно, запиши таблицу через `w`.

После записи таблицы укажи пути двух новых разделов из `fdisk -l`. Сверь с номерами, которые только что создал.

```bash
udevadm settle
fdisk -l "$disk"
read -r -p 'Путь нового ESP: ' esp
read -r -p 'Путь нового раздела LUKS: ' cryptpart
lsblk -o PATH,PKNAME,PARTN,SIZE,TYPE,FSTYPE,MOUNTPOINTS -- "$esp" "$cryptpart"
esp_num=$(lsblk -dnro PARTN -- "$esp")
```

## 5. Форматировать и создать LUKS/LVM

Сверь, что оба раздела принадлежат выбранному диску и совпадают с двумя новыми номерами. Если в live-среде уже есть маппер `cryptroot` или группа `vg` на другом диске, выясни, какому диску они принадлежат, прежде чем продолжать. [cryptsetup](https://gitlab.com/cryptsetup/cryptsetup/-/wikis/home) · [Btrfs](https://btrfs.readthedocs.io/en/latest/mkfs.btrfs.html)

```bash
disk_name=$(lsblk -dnro KNAME -- "$disk")
[[ -b $esp && -b $cryptpart && ! $esp -ef $cryptpart && -n $esp_num ]] &&
  [[ $(lsblk -dnro PKNAME -- "$esp") == "$disk_name" &&
     $(lsblk -dnro PKNAME -- "$cryptpart") == "$disk_name" ]] &&
  mkfs.fat -F 32 "$esp" &&
  cryptsetup luksFormat --type luks2 "$cryptpart" &&
  cryptsetup open "$cryptpart" cryptroot
```

Проверь командой `lsblk "$cryptpart"`, что `cryptroot` находится под выбранным LUKS-разделом. Затем создай тома по [руководствам LVM](https://man7.org/linux/man-pages/man8/vgcreate.8.html) и [lvcreate](https://man7.org/linux/man-pages/man8/lvcreate.8.html).

```bash
read -r -p 'Размер swap LV, например 16G: ' swap_size

pvcreate /dev/mapper/cryptroot &&
  vgcreate vg /dev/mapper/cryptroot &&
  lvcreate -L "$swap_size" -n swap vg &&
  lvcreate -l 100%FREE -n root vg &&
  mkswap /dev/vg/swap &&
  mkfs.btrfs /dev/vg/root

lvs -o vg_name,lv_name,lv_size,devices vg
```

## 6. Создать подтома и смонтировать систему

```bash
mount -o subvolid=5,compress=zstd /dev/vg/root /mnt &&
  btrfs subvolume create /mnt/root &&
  btrfs subvolume create /mnt/home &&
  btrfs subvolume create /mnt/nix &&
  umount /mnt
```

```bash
mount -o subvol=root,compress=zstd /dev/vg/root /mnt &&
  mkdir -p /mnt/{boot,home,nix} &&
  mount -o subvol=home,compress=zstd /dev/vg/root /mnt/home &&
  mount -o subvol=nix,compress=zstd /dev/vg/root /mnt/nix &&
  mount -o umask=077 "$esp" /mnt/boot &&
  swapon /dev/vg/swap

findmnt -R /mnt
swapon --show
```

Проверь, что в `/mnt/boot` смонтирован **новый** ESP. Параметр `compress=zstd` уже есть в `system/boot.nix` и сохраняется после установки. [Опции монтирования Btrfs](https://btrfs.readthedocs.io/en/latest/ch-mount-options.html)

## 7. Подготовить конфиги

Перенеси актуальную копию репозитория в `/mnt/etc/nixos` со второго носителя или клонируй ветку с новой структурой. Если команды `git` в live-среде нет, открой оболочку с Git и продолжи в ней: `nix --extra-experimental-features 'nix-command flakes' shell github:NixOS/nixpkgs/nixos-26.11#git -c bash`.

```bash
# Пример для опубликованной ветки. Подставь её имя.
git clone --branch ИМЯ_ВЕТКИ https://github.com/Nhrust/nixos-config.git /mnt/etc/nixos
cd /mnt/etc/nixos
test -f system/configuration.nix && test -f home/home.nix
```

Создай локальный файл машины. Задай в нём имя компьютера и пользователя. Шаблон использует ручную регистрацию отдельной записи UEFI. `efiCanTouchVariables = false` позволяет Limine установить файлы на новый ESP, а запись мы создадим после установки. [Установщик Limine в Nixpkgs](https://github.com/NixOS/nixpkgs/blob/dd3cfcafd3168dacca0c76edcb40f60247041ade/nixos/modules/system/boot/loader/limine/limine-install.py)

```bash
cp -n system/machine.example.nix system/machine.nix
nano system/machine.nix
```

Сгенерируй описание оборудования. Если файл уже есть, сначала сохрани нужные локальные настройки.

```bash
nixos-generate-config --root /mnt --show-hardware-config > system/hardware-configuration.nix.new &&
  mv system/hardware-configuration.nix.new system/hardware-configuration.nix
cryptsetup luksUUID "$cryptpart"
```

Внутрь сгенерированного модуля добавь запись с реальным UUID **внешнего** раздела LUKS. При LVM поверх LUKS генератор может не добавить её сам.

```nix
boot.initrd.luks.devices.cryptroot.device = "/dev/disk/by-uuid/<UUID-LUKS>";
```

Если генератор уже создал такую запись, проверь UUID. Для `/boot` сверяй UUID нового FAT-раздела. В `swapDevices` оставь только новый дисковый LV. При одном таком устройстве `resume=` берётся из этой же записи. Если используешь несколько дисковых swap-устройств, явно укажи `resumeDevice` в `system/machine.nix`. [Исходник генератора NixOS](https://github.com/NixOS/nixpkgs/blob/dd3cfcafd3168dacca0c76edcb40f60247041ade/nixos/modules/installer/tools/nixos-generate-config.pl)

Для клавиатуры с ранней подсветкой есть необязательный блок `earlyKeyboardBacklight`. Это настройка этого репозитория: служба systemd в initrd запускается до запроса LUKS и выставляет уровень через интерфейс LED ядра. Заполняй блок только для устройства с известным именем LED и драйвером. [systemd.unit](https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html) · [Интерфейс LED ядра](https://docs.kernel.org/leds/leds-class.html)

## 8. Собрать и установить

Запускай `nixos-install` после успешной сборки. [Руководство по ручной установке NixOS](https://nixos.org/manual/nixos/stable/#sec-installation-manual)

```bash
nix --extra-experimental-features 'nix-command flakes' build \
  --no-link --no-update-lock-file \
  'path:/mnt/etc/nixos#nixosConfigurations.machine.config.system.build.toplevel'
```

```bash
nixos-install --flake 'path:/mnt/etc/nixos#machine' --no-root-passwd
```

После установки введи имя пользователя из `system/machine.nix` и назначь ему пароль. Команда проверит наличие учётной записи в установленной системе.

```bash
read -r -p 'Пользователь из system/machine.nix: ' nixos_user
if [[ $nixos_user =~ ^[a-z_][a-z0-9_-]*$ ]]; then
  nixos-enter --root /mnt -c "getent passwd '$nixos_user' && passwd '$nixos_user'"
fi
```

## 9. Добавить запись UEFI и перезагрузиться

Убедись, что файл Limine есть на новом ESP. При установке рядом проверь также прежние записи UEFI.

```bash
findmnt --mountpoint /mnt/boot
test -f /mnt/boot/EFI/limine/BOOTX64.EFI
grep -m1 'cmdline:' /mnt/boot/limine/limine.conf
efibootmgr -v
```

Сверь `resume=` в первой записи Limine с дисковым swap из `swapon --show`. Если указано другое устройство, исправь `swapDevices` или явный `resumeDevice` и повтори установку до перезагрузки.

Создай запись `NixOS` в меню прошивки. `--create` добавит её в порядок загрузки UEFI. Имеющиеся системы останутся доступны через меню прошивки. Если запись с таким именем уже есть, сначала проверь её раздел и путь. [Руководство efibootmgr](https://github.com/rhboot/efibootmgr)

```bash
efibootmgr --create --disk "$disk" --part "$esp_num" \
  --label NixOS --loader '\EFI\limine\BOOTX64.EFI'

efibootmgr -v
```

После проверки новой EFI-записи отключи новый swap, размонтируй дерево и закрой контейнер.

```bash
cd /
swapoff /dev/vg/swap &&
  umount -R /mnt &&
  vgchange -an vg &&
  cryptsetup close cryptroot &&
  reboot
```

Убери флешку при перезагрузке. В меню UEFI выбери запись NixOS. На первом запуске ожидаются запрос парольной фразы LUKS и приглашение входа в TTY. Standalone Home Manager активируется отдельно после входа.

## Первая активация Home Manager

После первого входа выполни команды под своим пользователем. Если нужно подключить Wi‑Fi, выбери сеть через `nmcli device wifi list` и подключись командой `nmcli --ask device wifi connect "ИМЯ_СЕТИ"`. Проверь DNS через `getent hosts github.com`. [NetworkManager](https://www.networkmanager.dev/docs/api/latest/nmcli-examples.html)

Рабочая копия уже лежит в `/etc/nixos`. Один раз передай её своему административному пользователю, чтобы он мог редактировать файлы, пользоваться Git и обновлять `flake.lock` без `sudo`. Команды выполняй из своей учётной записи, которой доверена системная пересборка.

```bash
sudo chown -R -- "$(id -u):$(id -g)" /etc/nixos
nix run 'path:/etc/nixos#home-manager' -- switch --flake 'path:/etc/nixos#user'
```

Команда запускает Home Manager из ревизии в `flake.lock` и применяет профиль `user`. Выйди из сессии и войди снова, чтобы интерактивный вход перешёл из Bash в Fish. [Standalone Home Manager](https://nix-community.github.io/home-manager/nix-flakes/standalone.html)

В `system/machine.nix` можно хранить имя машины, пользователя, группы, настройки Git и параметры оборудования. В `system/hardware-configuration.nix` хранятся устройства, UUID и точки монтирования. Эти файлы исключены из Git, но `path:/etc/nixos` всё равно передаёт их в Nix store. Пароли, приватные ключи и токены держи вне этого дерева. Например, ключи SSH хранятся в `~/.ssh`, а пароль пользователя задаётся командой `passwd`. [Секреты в Nix](https://nix.dev/manual/nix/stable/store/secrets.html)

Домашние настройки приложений читаются из `~/.config`, как обычно.

## Проверка после первой загрузки

1. **UEFI и диски.** Проверь, что NixOS стартует с новой записи, а Arch по-прежнему запускается из своего пункта UEFI. В NixOS сверь свой ESP, три подтома Btrfs и оба вида swap.

   ```bash
   uname -r
   lsblk -o NAME,TYPE,FSTYPE,MOUNTPOINTS
   findmnt --mountpoint /boot
   swapon --show
   cat /proc/cmdline
   ```

   Ожидаются ядро 6.18 LTS, ESP NixOS в `/boot`, zram и LV `swap`. Устройство в `resume=` должно совпадать с дисковым swap из `swapon --show` с учётом альтернативных имён одного устройства.

2. **TTY.** Открой tmux, проверь `y`, `nvim` и строку сети/заряда. На ноутбуке проверь блокировку после закрытия и открытия крышки. Отдельно оставь активный TTY без ввода на три минуты. В обоих случаях попробуй переключиться на другой VT и убедись, что доступ к открытой сессии требует пароль, а процессы в tmux продолжают работать. После разблокировки проверь обычное переключение на другой TTY.

3. **Гибернация.** Сохрани открытые документы, оставь в tmux тестовую сессию и выполни `sudo systemctl hibernate`. Включи машину, разблокируй LUKS и проверь, что прежняя сессия восстановилась и экран защищён блокировкой. [Возобновление systemd](https://www.freedesktop.org/software/systemd/man/latest/systemd-hibernate-resume-generator.html)

4. **SSH/SFTP.** Подключи машину к своему tailnet. Вход на `9728` обслуживает системный OpenSSH с паролем пользователя.

   ```bash
   sudo tailscale up
   sudo tailscale set --ssh=false
   tailscale ip -4
   tailscale ip -6
   sudo nft list table inet nixos-fw
   ```

   С другого устройства в tailnet подставь полученный адрес:

   ```bash
   ssh -4 -p 9728 alice@TAILSCALE_IPV4
   ssh -6 -p 9728 alice@TAILSCALE_IPV6
   sftp -P 9728 alice@TAILSCALE_IPV4
   ```

   Подставь своего пользователя вместо `alice`. В таблице nftables проверь `policy drop` для входящих и разрешение `9728/tcp` только на `tailscale0`.

   В панели Tailscale открой **Access controls** и проверь grants и старые ACL. Для доступа только с выбранных устройств убери или сузь любое правило, которое даёт лишним узлам доступ к этому хосту на `tcp:9728`. Правила складываются, поэтому узкий grant рядом с действующим `allow all` оставит широкий доступ. В policy tests проверь разрешение для выбранного узла и отсутствие разрешения для другого. [Как складываются grants](https://tailscale.com/docs/features/access-control/grants/grants-explained) · [Примеры grants](https://tailscale.com/docs/reference/examples/grants)

   С разрешённого устройства проверь SSH по обоим адресам Tailscale и вход через SFTP. Если есть другой узел, которому доступ не положен, повтори SSH по обоим адресам Tailscale с него. Затем повтори SSH по обычным LAN-адресам с другого устройства без маршрута через Tailscale. Для IPv6 LAN проверь, что у обеих машин есть доступные адреса в этой сети. На запрещённом пути соединение должно закончиться тайм-аутом или отказом до запроса пароля. [OpenSSH через Tailscale](https://tailscale.com/docs/reference/ssh-over-tailscale) · [Двойной стек nftables](https://wiki.nftables.org/wiki-nftables/index.php/Nftables_families)

## Быстрые команды в TTY

- В Fish сокращения `n`, `ff`, `cls`, `b` и `nv` раскрываются в `nvim`, `fastfetch`, `clear`, `btop` и `sudoedit`.
- `Ctrl+R` в Fish открывает поиск по истории через fzf. `rg 'текст' путь` ищет текст в файлах.
- В tmux нажми `Ctrl+b`, затем `[` для режима копирования. В Vi-режиме `Space` начинает выделение, `Enter` копирует, а `Ctrl+b`, затем `]` вставляет.
- Neovim при открытии файла возвращает курсор на последнюю позицию. Русский `langmap` позволяет выполнять обычные команды редактора, когда в терминале включена русская раскладка.
- В панели tmux время идёт после сети и батареи в формате `HH:MM`. Fastfetch запускается со штатным выводом. Настройки btop сохраняются из его меню.

Если новая система не стартует, смотри [восстановление с флешки](recovery.md).

## Раздельное обновление

Из рабочей копии в `/etc/nixos`:

```bash
cd /etc/nixos &&
  nix flake update nixpkgs &&
  sudo nixos-rebuild switch --flake 'path:/etc/nixos#machine'
```

```bash
cd /etc/nixos &&
  nix flake update home-manager home-nixpkgs &&
  home-manager switch --flake 'path:/etc/nixos#user'
```

Для воспроизводимости коммить `flake.lock` с проверенными ревизиями. Явный `path:` даёт Nix доступ к локальным файлам машины, исключённым из Git. [NixOS Manual](https://nixos.org/manual/nixos/stable/) · [Home Manager Manual](https://nix-community.github.io/home-manager/nix-flakes/standalone.html)

## Где менять конфиги

| Задача | Файл или каталог | Как применить |
|---|---|---|
| Имя машины, пользователь, группы, настройки Git | `system/machine.nix` | `ns` для системы, `hs` для Git |
| Оборудование, UUID и точки монтирования | `system/hardware-configuration.nix` | `ns`, затем перезагрузка для изменений загрузки |
| Limine, ядро, swap и подсветка до LUKS | `system/boot.nix` | `ns`, затем перезагрузка |
| Локали, раскладка, шрифт и цвета | `system/console.nix`, цвета в `system/palette.nix` | `ns` |
| Системный пакет | `environment.systemPackages` в `system/configuration.nix` | `ns` |
| Пользовательский пакет или переменная окружения | `home/home.nix` | `hs` |
| Конфиги Fish, Neovim, tmux | `home/fish/`, `home/neovim/`, `home/tmux/` | `hs`, затем перечитать конфиг или перезапустить приложение |
| Тема или частота обновления btop | Меню btop или `~/.config/btop/btop.conf` | Сохраняет приложение |
| NetworkManager, SSH/SFTP через Tailscale, nftables | `system/network.nix`, `system/remote-access.nix`, `system/firewall.nix` | `ns` |
| Крышка, простой, блокировка и гибернация | `system/power.nix` | `ns` |

`ns` и `hs` берут конфигурацию из `/etc/nixos` независимо от текущего каталога. После успешной пересборки они чистят старые поколения своего профиля. Что сохраняется и как запустить очистку вручную, описано в [гайде восстановления](recovery.md#очистка-поколений).

## Для диска, целиком отданного NixOS

Disko подходит для декларативного описания этой схемы на выделенном диске. Такой профиль стоит хранить отдельно и применять к явно выбранному устройству. Штатный сценарий Disko с уничтожением таблицы разделов предназначен для диска, содержимое которого можно стереть. [Disko Quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md)
