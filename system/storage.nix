{ machine, ... }:

{
  boot.initrd.services.lvm.enable = true;
  boot.resumeDevice = "/dev/${machine.hostName}-nix/swap";
  boot.kernelParams = [ "zswap.enabled=0" ];

  fileSystems."/".options = [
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
