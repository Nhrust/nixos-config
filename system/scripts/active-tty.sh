session=$(loginctl show-seat seat0 -p ActiveSession --value) || exit 1
[ -n "$session" ] || exit 1

type=$(loginctl show-session "$session" -p Type --value) || exit 1
[ "$type" = tty ] || exit 1

vt=$(loginctl show-session "$session" -p VTNr --value) || exit 1
case "$vt" in
    ""|0|*[!0-9]*) exit 1 ;;
esac

[ -c "/dev/tty$vt" ] || exit 1
printf '/dev/tty%s\n' "$vt"
