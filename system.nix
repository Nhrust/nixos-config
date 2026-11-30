{ config, pkgs, ... }:

let
  systemctl = "${config.systemd.package}/bin/systemctl";
  loginctl = "${config.systemd.package}/bin/loginctl";
  runtimeDir = "/run/nixos-tty";

  networkStatus = pkgs.writeShellApplication {
    name = "tty-network-status";
    runtimeInputs = [
      config.networking.networkmanager.package
      pkgs.gawk
      pkgs.coreutils
    ];

    text = ''
      case "$2" in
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
      printf '%s\n' "$status" > "${runtimeDir}/network.new"
      mv -f "${runtimeDir}/network.new" "${runtimeDir}/network"
    '';
  };

  activeTty = pkgs.writeShellScript "active-local-tty" ''
    session=$(${loginctl} show-seat seat0 -p ActiveSession --value) || exit 1
    [ -n "$session" ] || exit 1

    type=$(${loginctl} show-session "$session" -p Type --value) || exit 1
    [ "$type" = tty ] || exit 1

    vt=$(${loginctl} show-session "$session" -p VTNr --value) || exit 1
    case "$vt" in
      ""|0|*[!0-9]*) exit 1 ;;
    esac

    [ -c "/dev/tty$vt" ] || exit 1
    printf '/dev/tty%s\n' "$vt"
  '';

  idleLock = pkgs.writeShellApplication {
    name = "tty-idle-lock";
    runtimeInputs = [ pkgs.coreutils ];

    text = ''
      stamp="${runtimeDir}/last-lock"
      now=$(date +%s)

      if ${systemctl} is-active --quiet physlock.service; then
        printf '%s\n' "$now" > "$stamp"
        exit 0
      fi

      tty=$(${activeTty}) || exit 0
      last_input=$(stat -c %X -- "$tty")

      last_lock=0
      if [ -r "$stamp" ]; then
        read -r last_lock < "$stamp" || last_lock=0
      fi

      if (( now - last_input >= 180 && now - last_lock >= 180 )); then
        printf '%s\n' "$now" > "$stamp"
        ${systemctl} start --no-block physlock.service
      fi
    '';
  };
in
{
  networking.networkmanager = {
    enable = true;

    dispatcherScripts = [
      { source = "${networkStatus}/bin/tty-network-status"; }
    ];
  };

  networking.nftables.enable = true;
  networking.firewall = {
    enable = true;
    interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 9728 ];
  };

  services.tailscale = {
    enable = true;
    openFirewall = false;
  };

  services.openssh = {
    enable = true;
    ports = [ 9728 ];
    openFirewall = false;
    allowSFTP = true;

    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PubkeyAuthentication = false;
    };
  };

  console.colors = (import ./palette.nix).console;
  console.packages = [ pkgs.terminus_font ];
  fonts.packages = [ pkgs.nerd-fonts.terminess-ttf ];

  programs.fish.enable = true;
  environment.systemPackages = [ pkgs.brightnessctl ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;

  systemd.tmpfiles.rules = [ "d ${runtimeDir} 0755 root root -" ];

  systemd.sleep.settings.Sleep = {
    AllowSuspend = false;
    AllowHibernation = true;
  };

  services.logind.settings.Login = {
    HandlePowerKey = "hibernate";
    HandleSuspendKey = "ignore";
    HandleLidSwitch = "lock";
    HandleLidSwitchExternalPower = "lock";
    HandleLidSwitchDocked = "lock";
  };

  services.acpid = {
    enable = true;

    lidEventCommands = ''
      case " $1 " in
        *" close "*) ${systemctl} start --no-block physlock.service ;;
      esac
    '';
  };

  services.physlock = {
    enable = true;
    disableSysRq = true;
    lockOn.suspend = false;
    lockOn.hibernate = true;
  };

  systemd.services.physlock.serviceConfig.ExecCondition = "${activeTty}";

  systemd.services.tty-idle-lock = {
    after = [ "systemd-logind.service" "systemd-tmpfiles-setup.service" ];

    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${idleLock}/bin/tty-idle-lock";
    };
  };

  systemd.timers.tty-idle-lock = {
    wantedBy = [ "timers.target" ];

    timerConfig = {
      OnBootSec = "5s";
      OnUnitActiveSec = "5s";
      AccuracySec = "1s";
    };
  };
}