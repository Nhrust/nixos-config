{ pkgs, ... }:

{
  console = {
    inherit (import ../config/lang.nix) keyMap;
    font = "ter-116n";
    earlySetup = true;
    colors = (import ../config/palette.nix).console;
    packages = [ pkgs.terminus_font ];
  };

  boot.kernelParams = [ "consoleblank=180" ];
}
