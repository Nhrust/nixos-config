{ config, machine, pkgs, ... }:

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
      AllowUsers = [ machine.username ];
      PermitRootLogin = "no";
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PubkeyAuthentication = false;
    };
  };
}
