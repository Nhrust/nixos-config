{ config, lib, machine, pkgs, ... }:

let
  editor = "nvim";
  battery = pkgs.writeShellScriptBin "tmux-battery-status" (
    builtins.readFile ./tmux/battery-status.sh
  );
  status = pkgs.writeShellApplication {
    name = "tmux-status";
    runtimeInputs = [ battery ];
    text = builtins.readFile ./tmux/status.sh;
  };
in
{
  home = {
    inherit (machine) username;
    homeDirectory = "/home/${machine.username}";
    stateVersion = machine.homeStateVersion;
    sessionVariables = {
      EDITOR = editor;
      VISUAL = editor;
      SUDO_EDITOR = editor;
    };

    # Add packages with regular, editable application configs here.
    packages = with pkgs; [
      bat
      brightnessctl
      btop
      fastfetch
      openssh
      ripgrep
      nerd-fonts.terminess-ttf

      (writeShellApplication {
        name = "zen-doctor";
        runtimeInputs = [ coreutils util-linux ];
        text = builtins.readFile ./zen-doctor.sh;
      })
    ];
  };

  fonts.fontconfig.enable = true;

  programs = {
    home-manager.enable = true;

    fish = {
      enable = true;
      shellAbbrs = import ./fish/abbreviations.nix;
      interactiveShellInit = builtins.readFile ./fish/interactive.fish;
    };

    bash = {
      enable = true;
      initExtra = builtins.replaceStrings
        [ "@fish@" ]
        [ "${config.programs.fish.package}/bin/fish" ]
        (builtins.readFile ./fish/login.bash);
    };

    neovim = {
      enable = true;
      plugins = [ pkgs.vimPlugins.nvim-autopairs ];
      initLua = lib.concatMapStringsSep "\n" builtins.readFile [
        ./neovim/init.lua
        ./neovim/last-position.lua
        ./neovim/langmap.lua
      ];
    };

    tmux = {
      enable = true;
      shell = "${config.programs.fish.package}/bin/fish";
      keyMode = "vi";
      extraConfig = builtins.replaceStrings
        [ "@status@" ]
        [ "${status}/bin/tmux-status" ]
        (builtins.readFile ./tmux/tmux.conf);
    };

    fzf = {
      enable = true;
      enableFishIntegration = true;
    };

    git = {
      enable = true;
      settings.user = lib.filterAttrs (_: value: value != "") (machine.git or { });
    };

    yazi = {
      enable = true;
      enableFishIntegration = true;
      shellWrapperName = "y";
    };
  };
}
