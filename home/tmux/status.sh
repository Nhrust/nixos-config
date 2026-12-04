network=Offline
if [ -r /run/nixos-tty/network ]; then
    read -r network < /run/nixos-tty/network || network=Offline
fi

battery=$(tmux-battery-status)
if [ -n "$battery" ]; then
    printf '%s | %s\n' "$network" "$battery"
else
    printf '%s\n' "$network"
fi
