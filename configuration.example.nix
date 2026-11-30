let
  hostName = "pc";
  username = "alice";
in
{
  imports = [
    ./hardware-configuration.nix
    ./boot.nix
    ./system.nix
  ];

  networking.hostName = hostName;
  time.timeZone = "Europe/Moscow";
  i18n.defaultLocale = "en_US.UTF-8";

  console = {
    keyMap = "us";
    font = "ter-116n";
    earlySetup = true;
  };

  boot.resumeDevice = "/dev/${hostName}-nix/swap";

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" ];
  };

  services.openssh.settings.AllowUsers = [ username ];

  home-manager.users.${username} = {
    imports = [ ./home.nix ];
    home.stateVersion = "26.11";
  };

  system.stateVersion = "26.11";
}