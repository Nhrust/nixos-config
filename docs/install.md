# Установка NixOS 26.11 рядом с Arch

Ручная установка на x86_64 с UEFI и существующей таблицей GPT. Для NixOS нужны два новых раздела в нераспределённой области диска. Дальше используется пример `zen` и пользователь `k2tref`. Команды рассчитаны на Bash. Из Fish сначала запусти `bash` отдельной командой.

| Назначение | Имя | Размер |
|---|---|---|
| Новый ESP в `/boot` | GPT `zen-esp`, FAT32 `ZEN-EFI` | 1 ГиБ |
| Новый раздел LUKS2 | GPT и маппер `zen-crypt`, метка `ZEN-CRYPT` | Остальное выделенное место |
| LVM-группа внутри LUKS | `zen-nix` | Объём контейнера |
| LV для гибернации | `swap`, метка `ZEN-SWAP` | По объёму RAM и доступному месту |
| Основной LV | `main`, метка Btrfs `ZEN-MAIN` | Остаток группы |
| Подтома Btrfs | `root`, `home` и `nix` | Общий пул места |

## 1. Скачать и сверить ISO

После официальной публикации выбери **Minimal, 64-bit Intel/AMD**. Возьми прямую ссылку на конкретный ISO и его SHA-256 с одной страницы релиза. Приглашение `read` принимает ссылку и 64 символа хеша. [Загрузка NixOS](https://nixos.org/download/#nixos-iso) · [Каталог релизов](https://releases.nixos.org/?prefix=nixos/26.11/)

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
lsblk -o PATH,SIZE,MODEL,SERIAL,TYPE,FSTYPE,PARTLABEL,MOUNTPOINTS
```

Запиши текущий `BootOrder` и номера EFI-записей Arch. Перед изменением GPT сохрани данные Arch и его ESP на отдельный носитель.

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

Выбери внутренний диск целиком. Проверь **нераспределённое место GPT**. Если его нет, остановись на этом шаге. Уменьшение разделов Arch зависит от его файловой системы и схемы шифрования. [Руководство util-linux](https://man7.org/linux/man-pages/man8/sfdisk.8.html)

```bash
read -r -p 'Внутренний диск целиком, например /dev/nvme0n1: ' disk
fdisk -l "$disk"
sfdisk --list-free "$disk"
lsblk -o PATH,SIZE,FSTYPE,PARTLABEL,MOUNTPOINTS -- "$disk"
free -h
```

Сохрани вывод `sfdisk --dump "$disk"` на отдельном носителе. Для swap с гибернацией отправная точка — объём RAM, округлённый вверх. В этой же области должны поместиться ESP и Btrfs.

## 4. Создать разделы в fdisk

```bash
fdisk "$disk"
```

1. `p` — зафиксируй номера, начало и конец старых разделов. Таблица должна быть GPT.
2. `F` — проверь границы свободного промежутка.
3. `n` — создай ESP в этом промежутке. Размер `+1G`. Командой `t` назначь новому разделу тип **EFI System**.
4. `n` — создай раздел LUKS в оставшейся выделенной области. Командой `t` назначь тип **Linux LUKS**. `L` показывает список типов.
5. `p` — сравни границы всех старых разделов с первой распечаткой. При расхождениях выходи через `q`. Если всё верно, запиши таблицу через `w`.

Задай имена только двум новым номерам, которые видны в `fdisk -l`.

```bash
udevadm settle
fdisk -l "$disk"
read -r -p 'Номер нового ESP: ' esp_num
read -r -p 'Номер нового LUKS-раздела: ' crypt_num

nixos_host=zen
nixos_user=k2tref
vg="$nixos_host-nix"
mapper="$nixos_host-crypt"
label_prefix=$(printf '%s' "$nixos_host" | tr '[:lower:]' '[:upper:]')
```

Выполняй следующий блок только после проверки, что номера различаются и относятся к новым разделам.

```bash
sfdisk --part-label "$disk" "$esp_num" "$nixos_host-esp"
sfdisk --part-label "$disk" "$crypt_num" "$nixos_host-crypt"
udevadm settle

esp=$(readlink -e "/dev/disk/by-partlabel/$nixos_host-esp")
cryptpart=$(readlink -e "/dev/disk/by-partlabel/$nixos_host-crypt")
lsblk -o PATH,PKNAME,PARTN,SIZE,TYPE,FSTYPE,PARTLABEL,MOUNTPOINTS -- "$disk"
printf 'ESP: %s\nLUKS: %s\n' "$esp" "$cryptpart"
```

Перед форматированием сверь, что оба пути непустые, разные, принадлежат выбранному диску и совпадают с двумя новыми номерами. При повторяющихся GPT-именах возьми пути напрямую из таблицы и перепроверь номера. FAT-метка вида `ZEN-EFI` должна укладываться в 11 символов.

## 5. Форматировать и создать LUKS/LVM

Команды ниже форматируют **только проверенные новые разделы**. `cryptsetup` попросит отдельную парольную фразу LUKS. [cryptsetup](https://gitlab.com/cryptsetup/cryptsetup/-/wikis/home) · [Btrfs](https://btrfs.readthedocs.io/en/latest/mkfs.btrfs.html)

```bash
mkfs.fat -F 32 -n "$label_prefix-EFI" "$esp" &&
  cryptsetup luksFormat --type luks2 --label "$label_prefix-CRYPT" "$cryptpart" &&
  cryptsetup open "$cryptpart" "$mapper"
```

```bash
read -r -p 'Размер swap LV, например 16G: ' swap_size

pvcreate "/dev/mapper/$mapper" &&
  vgcreate "$vg" "/dev/mapper/$mapper" &&
  lvcreate -L "$swap_size" -n swap "$vg" &&
  lvcreate -l 100%FREE -n main "$vg" &&
  mkswap -L "$label_prefix-SWAP" "/dev/$vg/swap" &&
  mkfs.btrfs -L "$label_prefix-MAIN" "/dev/$vg/main"

lvs -o vg_name,lv_name,lv_size,devices "$vg"
```

## 6. Создать подтома и смонтировать систему

```bash
mount -o subvolid=5,compress=zstd "/dev/$vg/main" /mnt &&
  btrfs subvolume create /mnt/root &&
  btrfs subvolume create /mnt/home &&
  btrfs subvolume create /mnt/nix &&
  umount /mnt
```

```bash
mount -o subvol=root,compress=zstd "/dev/$vg/main" /mnt &&
  mkdir -p /mnt/{boot,home,nix} &&
  mount -o subvol=home,compress=zstd "/dev/$vg/main" /mnt/home &&
  mount -o subvol=nix,compress=zstd "/dev/$vg/main" /mnt/nix &&
  mount -o umask=077 "$esp" /mnt/boot &&
  swapon "/dev/$vg/swap"

findmnt -R /mnt
swapon --show
```

Проверь, что в `/mnt/boot` смонтирован **новый** ESP. Параметр `compress=zstd` уже есть в `system/storage.nix` и сохраняется после установки. [Опции монтирования Btrfs](https://btrfs.readthedocs.io/en/latest/ch-mount-options.html)

## 7. Подготовить конфиги

Перенеси актуальную копию репозитория в `/mnt/etc/nixos` со второго носителя или клонируй Git-ветку с папками `system/` и `home/`. При необходимости Git можно получить через `nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git`.

```bash
# Пример для опубликованной ветки. Подставь её имя.
git clone --branch ИМЯ_ВЕТКИ https://github.com/Nhrust/nixos-config.git /mnt/etc/nixos
cd /mnt/etc/nixos
test -f system/system.nix && test -f home/home.nix
```

Скопируй `config/configuration.example.nix` в `config/configuration.nix` и укажи параметры машины. На общей с Arch машине выставь `efiCanTouchVariables = false`. Limine запишет файлы на новый ESP, а EFI-запись создадим вручную под отдельным именем. Это важно, потому что штатный установщик ищет имеющуюся запись с именем `Limine` и может её заменить. [Установщик Limine в Nixpkgs](https://github.com/NixOS/nixpkgs/blob/8ffbc60b79e394393670d18a3c9a6b3d72aac6eb/nixos/modules/system/boot/loader/limine/limine-install.py)

```nix
{
  hostName = "zen";
  username = "k2tref";
  consoleFont = "ter-116n";
  git = {
    name = "";
    email = "";
  };

  extraGroups = [ "wheel" "networkmanager" ];
  efiCanTouchVariables = false;
  systemStateVersion = "26.11";
  homeStateVersion = "26.11";
}
```

Сгенерируй описание оборудования. Если файл уже есть, сначала сохрани нужные локальные настройки.

```bash
nixos-generate-config --root /mnt --show-hardware-config > config/hardware-configuration.nix.new &&
  mv config/hardware-configuration.nix.new config/hardware-configuration.nix
cryptsetup luksUUID "$cryptpart"
```

Внутрь сгенерированного модуля добавь запись с реальным UUID **внешнего** раздела LUKS. При LVM поверх LUKS генератор может не добавить её сам.

```nix
boot.initrd.luks.devices."zen-crypt".device = "/dev/disk/by-uuid/<UUID-LUKS>";
```

В `config/hardware-configuration.nix` проверь четыре точки монтирования, Btrfs-подтома и `swapDevices`. В `swapDevices` должен остаться только LV новой системы. `boot.resumeDevice` из `system/storage.nix` уже указывает на `/dev/zen-nix/swap` по имени хоста. [Исходник генератора NixOS](https://github.com/NixOS/nixpkgs/blob/8ffbc60b79e394393670d18a3c9a6b3d72aac6eb/nixos/modules/installer/tools/nixos-generate-config.pl)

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

После успешной установки назначь пароль учётной записи, который понадобится для первого входа в TTY.

```bash
nixos-enter --root /mnt -c "passwd $nixos_user"
```

## 9. Добавить запись UEFI и перезагрузиться

Убедись, что файл Limine есть на новом ESP и прежняя запись Arch на месте.

```bash
findmnt /mnt/boot
ls -l /mnt/boot/efi/limine/BOOTX64.EFI
efibootmgr -v
```

Создай запись под **уникальным именем** для NixOS. `--create` добавит её в порядок загрузки UEFI. Arch останется доступен через меню прошивки. Если запись с таким именем уже есть, сначала проверь её раздел и путь. [Руководство efibootmgr](https://github.com/rhboot/efibootmgr)

```bash
efibootmgr --create --disk "$disk" --part "$esp_num" \
  --label "NixOS $nixos_host" --loader '\EFI\limine\BOOTX64.EFI'

efibootmgr -v
```

После проверки обеих EFI-записей отключи новый swap, размонтируй дерево и закрой контейнер.

```bash
cd /
swapoff "/dev/$vg/swap" &&
  umount -R /mnt &&
  vgchange -an "$vg" &&
  cryptsetup close "$mapper" &&
  reboot
```

Убери флешку при перезагрузке. В меню UEFI можно явно выбрать `NixOS zen`. На первом запуске ожидаются запрос парольной фразы LUKS и вход `k2tref` в TTY. Standalone Home Manager активируется отдельно после входа.

## Первая активация Home Manager

После первого входа выполни команды под своим пользователем. Создай рабочую копию в домашней папке из того же дерева, которым устанавливалась система. Копия включает локальные `config/configuration.nix` и `config/hardware-configuration.nix`.

```bash
repo="$HOME/nixos-config"
test ! -e "$repo" && test ! -L "$repo" &&
  sudo cp -a -- /etc/nixos "$repo" &&
  sudo chown -R -- "$(id -u):$(id -g)" "$repo"
```

Если каталог уже есть, сначала сверь его содержимое и перенеси только недостающие локальные файлы. Дальше и системную сборку, и Home Manager запускай из этой рабочей копии. В `config/configuration.nix` можно заполнить `git.name` и `git.email`. `consoleFont` задаёт имя PSF-шрифта из пакетов системной консоли.

```bash
cd "$HOME/nixos-config" &&
  activation=$(nix build --no-link --no-update-lock-file --print-out-paths \
    'path:.#homeConfigurations.user.activationPackage') &&
  "$activation/activate"
```

Выйди из сессии и войди снова, чтобы интерактивный вход перешёл из Bash в Fish. [Standalone Home Manager](https://nix-community.github.io/home-manager/nix-flakes/standalone.html)

## Проверка после первой загрузки

1. **UEFI и диски.** Проверь, что NixOS стартует с новой записи, а Arch по-прежнему запускается из своего пункта UEFI. В NixOS сверь свой ESP, три подтома Btrfs и оба вида swap.

   ```bash
   uname -r
   lsblk -o NAME,TYPE,FSTYPE,MOUNTPOINTS
   findmnt --mountpoint /boot
   swapon --show
   cat /proc/cmdline
   ```

   Ожидаются ядро 6.18, ESP NixOS в `/boot`, zram и LV `swap`. В командной строке ядра должен быть `resume=/dev/zen-nix/swap`.

2. **TTY.** Открой tmux, проверь `y`, `nvim` и строку сети/заряда. На ноутбуке закрой крышку и открой её снова. TTY должен быть заблокирован, а сессия tmux должна сохраниться. Повтори проверку после трёх минут простоя.

3. **Гибернация.** Сохрани открытые документы, оставь в tmux тестовую сессию и выполни `sudo systemctl hibernate`. Включи машину, разблокируй LUKS и проверь, что прежняя сессия восстановилась и экран защищён блокировкой. [Возобновление systemd](https://www.freedesktop.org/software/systemd/man/latest/systemd-hibernate-resume-generator.html)

4. **SSH/SFTP.** Подключи `zen` к своему tailnet. Вход на `9728` обслуживает системный OpenSSH с паролем пользователя.

   ```bash
   sudo tailscale up
   sudo tailscale set --ssh=false
   tailscale ip -4
   ```

   С другого устройства в tailnet подставь полученный адрес:

   ```bash
   ssh -p 9728 k2tref@NIXOS_TAILSCALE_IP
   sftp -P 9728 k2tref@NIXOS_TAILSCALE_IP
   ```

   Затем повтори SSH по **LAN-адресу** с другого устройства в обычной локальной сети. Ожидай тайм-аут или отказ соединения до аутентификации. Если SSH показывает запрос пароля или `Permission denied`, служба уже достижима по LAN. Для ограничения доступа внутри tailnet дай нужным устройствам grant на TCP 9728. [OpenSSH через Tailscale](https://tailscale.com/docs/reference/ssh-over-tailscale) · [Примеры grants](https://tailscale.com/docs/reference/examples/grants)

## Быстрые команды в TTY

- В Fish сокращения `n`, `ff`, `cls`, `b` и `nv` раскрываются в `nvim`, `fastfetch`, `clear`, `btop` и `sudoedit`.
- `Ctrl+R` в Fish открывает поиск по истории через fzf. `rg 'текст' путь` ищет текст в файлах.
- В tmux нажми `Ctrl+b`, затем `[` для режима копирования. В Vi-режиме `Space` начинает выделение, `Enter` копирует, а `Ctrl+b`, затем `]` вставляет.
- Neovim при открытии файла возвращает курсор на последнюю позицию. Русский `langmap` позволяет выполнять обычные команды редактора, когда в терминале включена русская раскладка.
- В панели tmux время идёт после сети и батареи в формате `HH:MM`. `ff` показывает пользователя и хост, ОС, ядро, модель машины, процессор и оболочку.
- `zen-doctor` выводит состояние ESP, swap и устройства возобновления, основных служб и свободного места в `/nix`. Запускай его под обычным пользователем. Предупреждения сопровождаются ненулевым кодом выхода.

Если новая система не стартует, смотри [восстановление с флешки](recovery.md).

## Раздельное обновление

Из корня репозитория:

```bash
nix flake update nixpkgs &&
  sudo nixos-rebuild switch --flake 'path:.#machine'
```

```bash
nix flake update home-manager home-nixpkgs &&
  home-manager switch --flake 'path:.#user'
```

Для воспроизводимости коммить `flake.lock` с теми ревизиями, которые проверил. Явный `path:` даёт Nix доступ к локальным файлам, исключённым из Git. [NixOS Manual](https://nixos.org/manual/nixos/stable/) · [Home Manager Manual](https://nix-community.github.io/home-manager/nix-flakes/standalone.html)

## Добавление приложений

Утилиты, которым достаточно установки пакета, добавляй в `config/packages.nix`. Список `system` применяется через `nixos-rebuild switch`, список `home` — через `home-manager switch`. Каждый список использует Nixpkgs своего профиля.

```nix
pkgs:

with pkgs;
{
  system = [ usbutils ];
  home = [ jq tree ];
}
```

Для приложений со своими настройками создай папку и одноимённый Nix-модуль в `system/apps/` или `home/apps/`. Добавь путь к модулю в `system/apps/system-apps.nix` или `home/apps/home-apps.nix`. Штатный конфиг программы и скрипты храни рядом.

NetworkManager и его диспетчер лежат в `system/apps/networkmanager/`. Входящий SSH/SFTP обслуживает системный OpenSSH, а клиент SSH устанавливает Home Manager. Правила входящего доступа объявлены в `system/firewall.nix`.

## Для диска, целиком отданного NixOS

Disko подходит для декларативного описания этой схемы на выделенном диске. Такой профиль стоит хранить отдельно и применять к явно выбранному устройству. Штатный сценарий Disko с уничтожением таблицы разделов предназначен для диска, содержимое которого можно стереть. [Disko Quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md)
