{ pkgs, ... }:

{
  imports = [
    ./bat/bat.nix
    ./brightnessctl/brightnessctl.nix
    ./btop/btop.nix
    ./fastfetch/fastfetch.nix
    ./fish/fish.nix
    ./fzf/fzf.nix
    ./git/git.nix
    ./neovim/neovim.nix
    ./ripgrep/ripgrep.nix
    ./ssh/ssh.nix
    ./terminess/terminess.nix
    ./tmux/tmux.nix
    ./yazi/yazi.nix
    ./zen-doctor/zen-doctor.nix
  ];

  home.packages = (import ../../config/packages.nix pkgs).home;
}
