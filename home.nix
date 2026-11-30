{ pkgs, ... }:

let
  statusLine = pkgs.writeShellScript "tmux-network-battery" ''
    network=Offline
    if [ -r /run/nixos-tty/network ]; then
      read -r network < /run/nixos-tty/network || network=Offline
    fi
    printf '%s' "$network"

    separator=' | '
    for battery in /sys/class/power_supply/*; do
      [[ -r "$battery/type" && $(< "$battery/type") == Battery ]] || continue
      [[ ! -r "$battery/scope" || $(< "$battery/scope") != Device ]] || continue
      [[ ! -r "$battery/present" || $(< "$battery/present") != 0 ]] || continue
      [[ -r "$battery/capacity" ]] || continue

      read -r percent < "$battery/capacity" || continue
      [[ $percent =~ ^[0-9]+$ ]] || continue

      charging=
      if [[ -r "$battery/status" && $(< "$battery/status") == Charging ]]; then
        charging=+
      fi

      printf '%s%s%%%s' "$separator" "$percent" "$charging"
      separator=' '
    done
    printf '\n'
  '';
in
{
  home.sessionVariables = {
    EDITOR = "nvim";
    SUDOEDITOR = "nvim";
  };

  home.packages = [ pkgs.fastfetch ];

  programs.git.enable = true;
  programs.bat.enable = true;

  programs.btop = {
    enable = true;
    settings.vim_keys = true;
  };

  programs.bash = {
    enable = true;
    initExtra = ''
      if [[ $- == *i* && ! -v BASH_EXECUTION_STRING ]] && shopt -q login_shell; then
        exec ${pkgs.fish}/bin/fish --login
      fi
    '';
  };

  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      fish_vi_key_bindings
    '';
  };

  programs.yazi = {
    enable = true;
    enableFishIntegration = true;
    shellWrapperName = "y";
  };

  programs.tmux = {
    enable = true;
    shell = "${pkgs.fish}/bin/fish";
    keyMode = "vi";

    extraConfig = ''
      set -g status-interval 10
      set -g status-right '#(${statusLine})'
    '';
  };

  programs.neovim = {
    enable = true;
    plugins = [ pkgs.vimPlugins.nvim-autopairs ];

    initLua = ''
      vim.opt.expandtab = true
      vim.opt.tabstop = 4
      vim.opt.softtabstop = 4
      vim.opt.shiftwidth = 4
      vim.opt.number = true

      vim.opt.termguicolors = false
      vim.opt.background = "dark"
      vim.cmd.colorscheme("vim")

      require("nvim-autopairs").setup({})
    '';
  };
}