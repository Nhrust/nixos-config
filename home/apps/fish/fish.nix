{ config, ... }:

{
  programs.fish = {
    enable = true;
    shellAbbrs = import ./abbreviations.nix;
    interactiveShellInit = builtins.readFile ./interactive.fish;
  };

  programs.bash = {
    enable = true;
    initExtra = builtins.replaceStrings
      [ "@fish@" ]
      [ "${config.programs.fish.package}/bin/fish" ]
      (builtins.readFile ./login.bash);
  };
}
