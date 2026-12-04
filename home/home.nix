{ lib, machine, pkgs, ... }:

{
  imports = [
    ./fish.nix
    ./neovim.nix
    ./tmux.nix
  ];

  home = {
    inherit (machine) username;
    homeDirectory = "/home/${machine.username}";
    stateVersion = machine.homeStateVersion;
    sessionVariables = import ../config/environment.nix;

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
        text = builtins.readFile ./files/zen-doctor.sh;
      })
    ];
  };

  fonts.fontconfig.enable = true;

  programs = {
    home-manager.enable = true;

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
