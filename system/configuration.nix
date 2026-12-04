{ machine, pkgs, ... }:

let
  lang = import ../config/lang.nix;
in
{
  imports = [
    ../config/hardware-configuration.nix
    ./boot.nix
    ./storage.nix
    ./network.nix
    ./ssh.nix
    ./firewall.nix
    ./console.nix
    ./keyboard-backlight.nix
    ./power.nix
    ./tty-lock.nix
  ];

  networking.hostName = machine.hostName;
  time.timeZone = lang.timeZone;
  i18n = {
    inherit (lang) defaultLocale extraLocaleSettings supportedLocales;
  };

  users.users.${machine.username} = {
    isNormalUser = true;
    inherit (machine) extraGroups;
  };

  environment.systemPackages = with pkgs; [ git ];
  services.udev.packages = [ pkgs.brightnessctl ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = machine.systemStateVersion;
}
