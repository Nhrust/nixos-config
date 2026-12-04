idle_seconds=$1
stamp=/run/nixos-tty-lock/last-lock
now=$(date +%s)

if systemctl is-active --quiet physlock.service; then
    printf '%s\n' "$now" > "$stamp"
    exit 0
fi

tty=$(active-local-tty) || exit 0
last_input=$(stat -c %X -- "$tty")

last_lock=0
if [ -r "$stamp" ]; then
    read -r last_lock < "$stamp" || last_lock=0
fi

if (( now - last_input >= idle_seconds && now - last_lock >= idle_seconds )); then
    # The next tick records the lock only after the service becomes active.
    systemctl start --no-block physlock.service
fi
