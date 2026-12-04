{ pkgs, ... }:

{
  console = {
    inherit (import ../lang.nix) keyMap;
    font = "ter-116n";
    earlySetup = true;
    colors = (import ../palette.nix).console;
    packages = [ pkgs.terminus_font ];
  };

  boot.kernelParams = [ "consoleblank=180" ];
}
