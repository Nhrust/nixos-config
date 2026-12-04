{ machine, pkgs, ... }:

{
  console = {
    inherit (import ../config/lang.nix) keyMap;
    font = machine.consoleFont or "ter-116n";
    earlySetup = true;
    colors = (import ../config/palette.nix).console;
    packages = [ pkgs.terminus_font ];
  };

  boot.kernelParams = [ "consoleblank=180" ];
}
