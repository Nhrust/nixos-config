{ lib, pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    plugins = [ pkgs.vimPlugins.nvim-autopairs ];
    initLua = lib.concatMapStringsSep "\n" builtins.readFile [
      ./files/neovim/init.lua
      ./files/neovim/last-position.lua
      ./files/neovim/langmap.lua
    ];
  };
}
