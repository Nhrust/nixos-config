{ config, ... }:

{
  programs.fish = {
    enable = true;
    shellAbbrs = import ./files/fish/abbreviations.nix;
    interactiveShellInit = builtins.readFile ./files/fish/interactive.fish;
  };

  programs.bash = {
    enable = true;
    initExtra = builtins.replaceStrings
      [ "@fish@" ]
      [ "${config.programs.fish.package}/bin/fish" ]
      (builtins.readFile ./files/fish/login.bash);
  };
}
