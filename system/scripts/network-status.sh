case "${2-}" in
    up|down|connectivity-change|reapply) ;;
    *) exit 0 ;;
esac

types=$(LC_ALL=C nmcli -t -g TYPE connection show --active)
status=$(awk '
    /^(ethernet|802-3-ethernet)$/ { lan = 1 }
    /^(wifi|802-11-wireless)$/   { wifi = 1 }
    END {
        if (lan && wifi) print "LAN + WIFI"
        else if (lan) print "LAN"
        else if (wifi) print "WIFI"
        else print "Offline"
    }
' <<< "$types")

umask 022
printf '%s\n' "$status" > /run/nixos-tty/network.new
mv -f /run/nixos-tty/network.new /run/nixos-tty/network
