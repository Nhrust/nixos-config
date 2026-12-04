{ machine, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./boot.nix
    ./network.nix
    ./remote-access.nix
    ./firewall.nix
    ./console.nix
    ./power.nix
  ];

  networking.hostName = machine.hostName;

  users.users.${machine.username} = {
    isNormalUser = true;
    inherit (machine) extraGroups;
  };

  environment.systemPackages = with pkgs; [ git ];
  services.udev.packages = [ pkgs.brightnessctl ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = machine.systemStateVersion;
}
