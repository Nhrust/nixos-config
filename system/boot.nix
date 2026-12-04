{ machine, pkgs, ... }:

{
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  boot.loader = {
    timeout = 2;
    efi.canTouchEfiVariables = machine.efiCanTouchVariables;

    limine = {
      enable = true;
      enableEditor = false;
      efiInstallAsRemovable = false;
      maxGenerations = 3;
      extraConfig = "quiet: yes";
    };
  };

  boot.consoleLogLevel = 4;
  boot.kernelParams = [
    "quiet"
    "rd.systemd.show_status=error"
    "systemd.show_status=error"
  ];
}
