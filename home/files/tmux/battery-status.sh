separator=
for battery in /sys/class/power_supply/*; do
    [[ -r "$battery/type" && $(< "$battery/type") == Battery ]] || continue
    [[ ! -r "$battery/scope" || $(< "$battery/scope") != Device ]] || continue
    [[ ! -r "$battery/present" || $(< "$battery/present") != 0 ]] || continue
    [[ -r "$battery/capacity" ]] || continue

    read -r percent < "$battery/capacity" || continue
    [[ $percent =~ ^[0-9]+$ ]] || continue

    charging=
    if [[ -r "$battery/status" && $(< "$battery/status") == Charging ]]; then
        charging=+
    fi

    printf '%s%s%%%s' "$separator" "$percent" "$charging"
    separator=' '
done
printf '\n'
