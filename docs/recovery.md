# Обслуживание и восстановление NixOS

## Откат системы

В течение двух секунд скрытого отсчёта Limine нажми клавишу и выбери предыдущую запись NixOS. Для программ и конфигов Home Manager есть отдельный откат через `home-manager switch --rollback`. [Руководство NixOS](https://nixos.org/manual/nixos/stable/) · [Home Manager](https://nix-community.github.io/home-manager/release-notes/rl-2511.html)

## Очистка поколений

После успешной пересборки `ns` и `hs` удаляют старые поколения своего профиля. Остаются текущее и ближайшее предыдущее. Если запущенная система загрузилась с ещё более раннего поколения, оно тоже сохраняется. После перезагрузки следующий `ns` может его удалить. При ручном откате поколения новее выбранного остаются доступными. Сборщик мусора запускается после удаления поколений.

После первого запуска проверь загрузку и гибернацию, прежде чем начинать очищать поколения. У Home Manager текущая запись помечена `(current)`. Параметр `boot.loader.limine.maxGenerations = 2` ограничивает записи в меню. Если загруженное поколение старше двух последних, оно может сохраниться в Nix store, даже когда его уже нет в меню. [Поколения Nix](https://nix.dev/manual/nix/stable/command-ref/nix-env/delete-generations.html) · [Сборка мусора](https://nix.dev/manual/nix/stable/package-management/garbage-collection.html)

```bash
readlink -f /run/booted-system
readlink -f /nix/var/nix/profiles/system
sudo nix-env -p /nix/var/nix/profiles/system --list-generations
home-manager generations
df -h /nix /boot
```

При ручной очистке два пути в начале должны совпадать. Если они различаются, сначала загрузись в текущее поколение и проверь его. В списках выбери только поколения, которые хочешь удалить. Номера у системы и Home Manager независимы.

```bash
# Пример синтаксиса. Подставь свои номера.
sudo nix-env -p /nix/var/nix/profiles/system --delete-generations 1 2
home-manager remove-generations 3 4
sudo nix-store --gc
df -h /nix /boot
```

Пропусти удаление для профиля, где осталось два поколения или меньше. Удалённые поколения исчезнут из списка отката. Результаты сборок и другие профили продолжают удерживать файлы, на которые ещё ссылаются.

## Переход на одну рабочую копию в /etc/nixos

Примени патч в актуальной рабочей копии. Перенеси её локальные файлы `config/machine.nix` и `config/hardware-configuration.nix` в `system/`. Если файл машины ещё называется `config/configuration.nix`, перенеси его как `system/machine.nix`. Сверь значения, если файлы в `system/` уже есть. Локальные правки в Fish, tmux и Neovim перенеси в папки `home/fish/`, `home/tmux/` и `home/neovim/`.

Если ты редактировал репозиторий в `~/nixos-config`, сохрани установочную копию и перенеси обновлённый репозиторий в `/etc/nixos`. Этот блок рассчитан на машину, где существуют обе копии. Выполни его под своим административным пользователем:

```bash
test -f "$HOME/nixos-config/system/machine.nix" &&
  test -f "$HOME/nixos-config/system/hardware-configuration.nix" &&
  backup=$(sudo mktemp -d /etc/nixos-backup.XXXXXX) &&
  sudo mv -- /etc/nixos "$backup/nixos" &&
  sudo cp -a -- "$HOME/nixos-config" /etc/nixos &&
  sudo chown -R -- "$(id -u):$(id -g)" /etc/nixos
```

Если рабочая копия уже в `/etc/nixos`, достаточно обновить её файлы. Система читает фактические точки монтирования и swap из аппаратного конфига. Если служба ранней подсветки уже описана там вручную, оставь `earlyKeyboardBacklight` в `system/machine.nix` незаполненным.

```bash
sudo nixos-rebuild build --flake 'path:/etc/nixos#machine' &&
  sudo nixos-rebuild switch --flake 'path:/etc/nixos#machine' &&
  home-manager switch --flake 'path:/etc/nixos#user'
```

После проверки используй для правок и обновлений `/etc/nixos`.

## Открыть систему с live USB

Загрузи NixOS ISO в UEFI. Если система в гибернации, сначала восстанови сеанс и штатно выключи её. При неудачном возобновлении остановись перед монтированием на запись. [Документация ядра Linux](https://docs.kernel.org/power/swsusp.html)

```bash
sudo -i
lsblk -o PATH,SIZE,TYPE,FSTYPE,MOUNTPOINTS
efibootmgr -v
```

Укажи пути ESP и LUKS с одного диска. Схема из гайда использует маппер `cryptroot`, группу `vg` и корневой том `/dev/vg/root`. Если восстанавливаешь более раннюю установку, подставь фактические имена из аппаратного конфига.

```bash
read -r -p 'Путь ESP NixOS: ' esp
read -r -p 'Путь раздела LUKS: ' cryptpart
lsblk -o PATH,PKNAME,SIZE,FSTYPE,MOUNTPOINTS -- "$esp" "$cryptpart"
```

Убедись, что `/mnt` свободен. При другой схеме подтомов используй имена из аппаратного конфига.

```bash
cryptsetup open "$cryptpart" cryptroot &&
  vgchange -ay vg &&
  mount -o subvol=root,compress=zstd /dev/vg/root /mnt &&
  mount -o subvol=home,compress=zstd /dev/vg/root /mnt/home &&
  mount -o subvol=nix,compress=zstd /dev/vg/root /mnt/nix &&
  mount -o umask=077 "$esp" /mnt/boot

findmnt -R /mnt
```

Для диагностики внутри системы выполни `nixos-enter --root /mnt`. Перед дальнейшими командами вернись в live через `exit`. [NixOS Wiki](https://wiki.nixos.org/wiki/Change_root)

## Пересобрать загрузочное поколение

Проверь UUID LUKS и дисковый swap в `/mnt/etc/nixos/system/hardware-configuration.nix`, а также устройство в `/mnt/boot`. При монтировании установленной системы в `/mnt` её рабочая копия доступна в `/mnt/etc/nixos`.

```bash
nix --extra-experimental-features 'nix-command flakes' build \
  --no-link --no-update-lock-file \
  'path:/mnt/etc/nixos#nixosConfigurations.machine.config.system.build.toplevel' &&
  nixos-install --root /mnt --flake 'path:/mnt/etc/nixos#machine' --no-root-passwd
```

Если загрузчик есть на нужном ESP, а UEFI-запись пропала, восстанови её [по шагу с efibootmgr](install.md#9-добавить-запись-uefi-и-перезагрузиться).

```bash
cd /
umount -R /mnt &&
  vgchange -an vg &&
  cryptsetup close cryptroot
```

## Резервная копия заголовка LUKS

Сверь путь раздела и сохрани заголовок на отдельный защищённый носитель. [Документация cryptsetup](https://gitlab.com/cryptsetup/cryptsetup/-/blob/a9b4478daf65e4d16b2a7830f4f6fcec9b3ed525/man/cryptsetup-luksHeaderBackup.8.adoc)

```bash
sudo cryptsetup luksHeaderBackup "$cryptpart" \
  --header-backup-file /ПУТЬ/НА/ОТДЕЛЬНЫЙ/НОСИТЕЛЬ/luks-header.img
```
