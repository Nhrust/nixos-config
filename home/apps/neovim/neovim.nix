{ pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    plugins = [ pkgs.vimPlugins.nvim-autopairs ];
    initLua = builtins.readFile ./init.lua;
  };
}
