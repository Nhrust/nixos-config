{ machine, pkgs, ... }:

{
  home = {
    inherit (machine) username;
    homeDirectory = "/home/${machine.username}";
    stateVersion = machine.homeStateVersion;
    sessionVariables = import ../../config/environment.nix;
    packages = [ pkgs.nerd-fonts.terminess-ttf ];
  };

  fonts.fontconfig.enable = true;
  programs.home-manager.enable = true;
}
