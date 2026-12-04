{ lib, machine, ... }:

{
  programs.git = {
    enable = true;
    settings.user = lib.filterAttrs (_: value: value != "") (machine.git or { });
  };
}
