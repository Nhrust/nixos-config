{ machine, ... }:

{
  home = {
    inherit (machine) username;
    homeDirectory = "/home/${machine.username}";
    stateVersion = machine.homeStateVersion;
    sessionVariables = import ../../config/environment.nix;
  };

  programs.home-manager.enable = true;
}
