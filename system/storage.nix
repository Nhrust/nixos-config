{ config, lib, machine, ... }:

let
  diskSwaps = config.swapDevices;
in
{
  boot.initrd.services.lvm.enable = true;

  # Derive resume from the installed disk swap device.
  boot.resumeDevice = lib.mkDefault (
    machine.resumeDevice or (if builtins.length diskSwaps == 1 then (builtins.head diskSwaps).device else "")
  );
  assertions = [
    {
      assertion = config.boot.resumeDevice != "";
      message = "Configure one disk swap LV, or set resumeDevice in config/machine.nix.";
    }
  ];
  boot.kernelParams = [ "zswap.enabled=0" ];

  fileSystems."/".options = [ "compress=zstd" ];
  fileSystems."/home".options = [ "compress=zstd" ];
  fileSystems."/nix".options = [ "compress=zstd" ];

  zramSwap = {
    enable = true;
    priority = 100;
  };
}
