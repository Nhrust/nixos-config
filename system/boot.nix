{ config, lib, machine, pkgs, utils, ... }:

let
  diskSwaps = config.swapDevices;
  keyboard = machine.earlyKeyboardBacklight or null;
  cryptsetupUnits = map
    (name: "systemd-cryptsetup@${utils.escapeSystemdPath name}.service")
    (builtins.attrNames config.boot.initrd.luks.devices);
in
{
  boot.kernelPackages = pkgs.linuxPackages_6_18;

  boot.loader = {
    timeout = 2;
    efi.canTouchEfiVariables = machine.efiCanTouchVariables;

    limine = {
      enable = true;
      enableEditor = false;
      efiInstallAsRemovable = false;
      maxGenerations = 2;
      extraConfig = "quiet: yes";
    };
  };

  boot.consoleLogLevel = 4;
  boot.kernelParams = [
    "quiet"
    "zswap.enabled=0"
    "rd.systemd.show_status=error"
    "systemd.show_status=error"
  ];

  boot.initrd.services.lvm.enable = true;

  # Derive resume from the installed disk swap device.
  boot.resumeDevice = lib.mkDefault (
    machine.resumeDevice or (if builtins.length diskSwaps == 1 then (builtins.head diskSwaps).device else "")
  );
  assertions = [
    {
      assertion = config.boot.resumeDevice != "";
      message = "Configure one disk swap LV, or set resumeDevice in system/machine.nix.";
    }
  ];

  fileSystems."/".options = [ "compress=zstd" ];
  fileSystems."/home".options = [ "compress=zstd" ];
  fileSystems."/nix".options = [ "compress=zstd" ];

  zramSwap = {
    enable = true;
    priority = 100;
  };

  boot.initrd.kernelModules = lib.mkIf (keyboard != null) [ keyboard.module ];

  boot.initrd.systemd.services.keyboard-backlight = lib.mkIf (keyboard != null) {
    wantedBy = cryptsetupUnits;
    before = cryptsetupUnits;
    after = [ "systemd-modules-load.service" ];

    unitConfig = {
      DefaultDependencies = false;
      ConditionPathExists = "/sys/class/leds/${keyboard.device}/brightness";
    };

    serviceConfig.Type = "oneshot";
    script = ''
      printf '%s\n' ${lib.escapeShellArg (toString keyboard.level)} > ${lib.escapeShellArg "/sys/class/leds/${keyboard.device}/brightness"}
    '';
  };
}
