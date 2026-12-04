{ machine, ... }:

let
  lang = import ../config/lang.nix;
in
{
  imports = [
    ../config/hardware-configuration.nix
    ./boot.nix
    ./storage.nix
    ./apps/system-apps.nix
    ./firewall.nix
    ./console.nix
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

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.stateVersion = machine.systemStateVersion;
}
