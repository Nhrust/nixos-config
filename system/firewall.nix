{ config, ... }:

{
  networking.nftables.enable = true;

  networking.firewall = {
    enable = true;
    interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts =
      config.services.openssh.ports;
  };
}
