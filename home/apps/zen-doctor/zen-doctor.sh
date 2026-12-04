status=0

failed() {
    printf 'WARN  %s\n' "$*"
    status=1
}

check_service() {
    if systemctl is-active --quiet "$1"; then
        printf 'OK    %s active\n' "$1"
    else
        failed "$1 inactive"
    fi
}

esp=$(findmnt -rn --mountpoint /boot --output SOURCE,FSTYPE) || esp=
if [[ "$esp" == *" vfat" ]]; then
    printf 'OK    ESP at /boot: %s\n' "$esp"
else
    failed "Expected a FAT ESP at /boot"
fi

resume_device=
if read -r -a kernel_params < /proc/cmdline; then
    for param in "${kernel_params[@]}"; do
        case "$param" in
            resume=*) resume_device=${param#resume=} ;;
        esac
    done
fi

if swaps=$(swapon --show=NAME,TYPE,SIZE,PRIO --noheadings --raw); then
    printf '\nSwap (NAME TYPE SIZE PRIO):\n%s\n' "${swaps:-none}"
    zram_active=0
    resume_active=0

    while read -r swap_name _; do
        [[ -n "$swap_name" ]] || continue
        if [[ "$swap_name" == /dev/zram* ]]; then
            zram_active=1
        fi
        if [[ -n "$resume_device" && "$resume_device" -ef "$swap_name" ]]; then
            resume_active=1
        fi
    done <<< "$swaps"

    if (( zram_active == 0 )); then
        failed "zram swap is inactive"
    fi
    if (( resume_active == 1 )); then
        printf 'OK    Resume swap: %s\n' "$resume_device"
    else
        failed "Resume device is not active swap: ${resume_device:-unset}"
    fi
else
    failed "Could not read the swap table"
fi

printf '\nServices:\n'
check_service NetworkManager.service
check_service tailscaled.service
check_service sshd.service
check_service tty-idle-lock.timer

if tailscale_ip=$(tailscale ip -4 2>/dev/null) && [[ -n "$tailscale_ip" ]]; then
    printf 'INFO  Tailscale IPv4: %s\n' "$tailscale_ip"
else
    printf 'INFO  No Tailscale IPv4 address\n'
fi

printf '\nSpace available for /nix/store:\n'
if ! df -h -- /nix/store; then
    failed "Could not read free space for /nix/store"
fi

exit "$status"
