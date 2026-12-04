{ config, lib, machine, utils, ... }:

let
  keyboard = machine.earlyKeyboardBacklight or null;
  cryptsetupUnits = map
    (name: "systemd-cryptsetup@${utils.escapeSystemdPath name}.service")
    (builtins.attrNames config.boot.initrd.luks.devices);
in
lib.mkIf (keyboard != null) {
  boot.initrd.kernelModules = [ keyboard.module ];

  boot.initrd.systemd.services.keyboard-backlight = {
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
