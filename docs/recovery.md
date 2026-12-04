# Восстановление NixOS на zen

Схема для машины с отдельным ESP NixOS, LUKS2 → LVM → Btrfs и Limine. Порядок действий от самой простой проверки к восстановлению из live-системы.

## Если меню Limine доступно

Нажми клавишу в течение двух секунд скрытого отсчёта и выбери предыдущее поколение NixOS. Если оно загрузилось и ты хочешь сделать его выбором по умолчанию:

```bash
sudo /run/current-system/bin/switch-to-configuration boot
```

[Управление поколениями NixOS](https://nixos.org/manual/nixos/stable/)

## Открыть систему с live USB

Загрузи NixOS ISO в UEFI. Если машина в гибернации, возобнови сеанс и штатно выключи её. При неудачном возобновлении остановись перед монтированием на запись. [Документация ядра Linux по гибернации](https://docs.kernel.org/power/swsusp.html)

```bash
sudo -i
lsblk -o PATH,SIZE,TYPE,FSTYPE,PARTLABEL,MOUNTPOINTS
efibootmgr -v
```

Сверь, что `zen-esp` и `zen-crypt` относятся к нужному диску. Выбери новые пути вручную, если такие имена есть на нескольких дисках. Убедись, что `/mnt` свободен.

```bash
esp=$(readlink -e /dev/disk/by-partlabel/zen-esp)
cryptpart=$(readlink -e /dev/disk/by-partlabel/zen-crypt)
printf 'ESP: %s\nLUKS: %s\n' "$esp" "$cryptpart"
```

```bash
cryptsetup open "$cryptpart" zen-crypt &&
  vgchange -ay zen-nix &&
  mount -o subvol=root,compress=zstd /dev/zen-nix/main /mnt &&
  mount -o subvol=home,compress=zstd /dev/zen-nix/main /mnt/home &&
  mount -o subvol=nix,compress=zstd /dev/zen-nix/main /mnt/nix &&
  mount -o umask=077 "$esp" /mnt/boot

findmnt -R /mnt
```

Для диагностики внутри системы:

```bash
nixos-enter --root /mnt
```

Вернись в live-оболочку командой `exit` перед следующими шагами. [Руководство по nixos-enter](https://wiki.nixos.org/wiki/Change_root)

## Пересобрать загрузочное поколение

Если проблема в конфиге, проверь `config/configuration.nix`, UUID LUKS в `config/hardware-configuration.nix` и правильность `/mnt/boot`. Используй пользовательскую рабочую копию, если её уже создал, иначе установочную копию.

```bash
repo=/mnt/home/k2tref/nixos-config
# До создания пользовательской копии используй: repo=/mnt/etc/nixos
test -f "$repo/flake.nix" &&
  nix --extra-experimental-features 'nix-command flakes' build \
    --no-link --no-update-lock-file \
    "path:$repo#nixosConfigurations.machine.config.system.build.toplevel" &&
  nixos-install --root /mnt --flake "path:$repo#machine" --no-root-passwd
```

Это команда восстановления загрузочного поколения после монтирования существующей системы. Форматирование и создание разделов остаются в [гайде установки](install.md).

Если Limine есть на новом ESP, а запись `NixOS zen` пропала из UEFI, восстанови её по [шагу с efibootmgr](install.md#9-добавить-запись-uefi-и-перезагрузиться). Старый ESP Arch остаётся отдельным.

```bash
cd /
umount -R /mnt &&
  vgchange -an zen-nix &&
  cryptsetup close zen-crypt
```

Затем перезагрузи компьютер через UEFI.

## Резервная копия заголовка LUKS

После успешной установки можно сохранить заголовок LUKS в файл на отдельном защищённом носителе. Сначала сверь устройство через `lsblk`. Заголовок храни вместе с резервными копиями, с ограниченным доступом. [Документация cryptsetup](https://gitlab.com/cryptsetup/cryptsetup/-/blob/a9b4478daf65e4d16b2a7830f4f6fcec9b3ed525/man/cryptsetup-luksHeaderBackup.8.adoc)

```bash
sudo cryptsetup luksHeaderBackup /dev/disk/by-partlabel/zen-crypt \
  --header-backup-file /ПУТЬ/НА/ОТДЕЛЬНЫЙ/НОСИТЕЛЬ/zen-luks-header.img
```
