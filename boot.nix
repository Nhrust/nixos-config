{ pkgs, ... }:

{
  boot.kernelPackages = pkgs.linuxKernel.packages.linux_latest;

  boot.loader = {
    timeout = 2;
    efi.canTouchEfiVariables = true;

    limine = {
      enable = true;
      enableEditor = false;
      maxGenerations = 3;
      extraConfig = "quiet: yes";
    };
  };

  boot.initrd.services.lvm.enable = true;
  boot.consoleLogLevel = 4;

  boot.kernelParams = [
    "quiet"
    "rd.systemd.show_status=3"
    "systemd.show_status=3"
    "consoleblank=180"
    "zswap.enabled=0"
  ];

  fileSystems."/" .options = [
    "compress=zstd"
    "x-systemd.device-timeout=infinity"
  ];

  fileSystems."/home".options = [ "compress=zstd" ];
  fileSystems."/nix".options = [ "compress=zstd" ];

  zramSwap = {
    enable = true;
    priority = 100;
  };
}