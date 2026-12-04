{ lib, pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    plugins = [ pkgs.vimPlugins.nvim-autopairs ];
    initLua = lib.concatMapStringsSep "\n" builtins.readFile [
      ./init.lua
      ./last-position.lua
      ./langmap.lua
    ];
  };
}
