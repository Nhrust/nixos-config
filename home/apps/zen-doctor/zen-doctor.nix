{ pkgs, ... }:

{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "zen-doctor";
      runtimeInputs = [ pkgs.coreutils pkgs.util-linux ];
      text = builtins.readFile ./zen-doctor.sh;
    })
  ];
}
