{ machine, ... }:

let
  lang = import ../lang.nix;
in
{
  imports = [
    ../hardware-configuration.nix
    ./boot.nix
    ./storage.nix
    ./network.nix
    ./console.nix
    ./power.nix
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
