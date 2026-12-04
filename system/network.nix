{ config, pkgs, ... }:

let
  networkStatus = pkgs.writeShellApplication {
    name = "tty-network-status";
    runtimeInputs = [ config.networking.networkmanager.package pkgs.gawk pkgs.coreutils ];
    text = builtins.readFile ./scripts/network-status.sh;
  };
in
{
  systemd.tmpfiles.rules = [ "d /run/nixos-tty 0755 root root -" ];

  networking.networkmanager = {
    enable = true;
    dispatcherScripts = [
      { source = "${networkStatus}/bin/tty-network-status"; }
    ];
  };
}
