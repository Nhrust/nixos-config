{ config, pkgs, ... }:

let
  battery = pkgs.writeShellScriptBin "tmux-battery-status" (
    builtins.readFile ./files/tmux/battery-status.sh
  );
  status = pkgs.writeShellApplication {
    name = "tmux-status";
    runtimeInputs = [ battery ];
    text = builtins.readFile ./files/tmux/status.sh;
  };
in
{
  programs.tmux = {
    enable = true;
    shell = "${config.programs.fish.package}/bin/fish";
    keyMode = "vi";
    extraConfig = builtins.replaceStrings
      [ "@status@" ]
      [ "${status}/bin/tmux-status" ]
      (builtins.readFile ./files/tmux/tmux.conf);
  };
}
