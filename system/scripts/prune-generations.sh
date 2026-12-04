usage() {
    printf 'Usage: prune-generations <system|home>\n' >&2
    exit 2
}

booted=
case "${1-}" in
    system)
        if (( EUID != 0 )); then
            printf 'System generation cleanup must run as root.\n' >&2
            exit 1
        fi
        profile=/nix/var/nix/profiles/system
        if [[ ! -e /run/booted-system ]]; then
            printf 'Cannot find the booted system; keeping all system generations.\n' >&2
            exit 1
        fi
        booted=/run/booted-system
        ;;
    home)
        if (( EUID == 0 )); then
            printf 'Run Home Manager generation cleanup as your own user.\n' >&2
            exit 1
        fi
        user_profiles="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles"
        if [[ -d "$user_profiles" ]]; then
            profile="$user_profiles/home-manager"
        else
            profile="${NIX_STATE_DIR:-/nix/var/nix}/profiles/per-user/$(id -un)/home-manager"
        fi
        ;;
    *) usage ;;
esac

if ! current=$(readlink -- "$profile"); then
    printf 'Cannot find current generation for %s; no generations removed.\n' "$profile" >&2
    exit 1
fi

prefix=${profile##*/}-
current=${current##*/}
if [[ $current != "$prefix"*'-link' ]]; then
    printf 'Unexpected profile link for %s; no generations removed.\n' "$profile" >&2
    exit 1
fi

current_id=${current#"$prefix"}
current_id=${current_id%-link}
if [[ ! $current_id =~ ^[1-9][0-9]*$ || ! -e $profile ]]; then
    printf 'Cannot identify current generation for %s; no generations removed.\n' "$profile" >&2
    exit 1
fi

shopt -s nullglob
previous_id=0
ids=()
for link in "$profile"-*-link; do
    filename=${link##*/}
    generation=${filename#"$prefix"}
    generation=${generation%-link}
    [[ -e "$link" && $generation =~ ^[1-9][0-9]*$ ]] || continue
    (( generation < current_id )) || continue
    if (( generation > previous_id )); then
        previous_id=$generation
    fi
    if [[ -z "$booted" || ! "$booted" -ef "$link" ]]; then
        ids+=("$generation")
    fi
done

remove=()
for generation in "${ids[@]}"; do
    if (( generation != previous_id )); then
        remove+=("$generation")
    fi
done
if (( ${#remove[@]} == 0 )); then
    exit 0
fi

if [[ $(basename -- "$(readlink -- "$profile")") != "$current" ]]; then
    printf 'Profile changed during cleanup; no generations removed.\n' >&2
    exit 1
fi
nix-env --profile "$profile" --delete-generations "${remove[@]}"
nix-store --gc
