{ config, pkgs, ... }:

let
  systemd = config.systemd.package;
  idleSeconds = 180;

  activeTty = pkgs.writeShellApplication {
    name = "active-local-tty";
    runtimeInputs = [ systemd ];
    text = builtins.readFile ./scripts/active-tty.sh;
  };

  idleLock = pkgs.writeShellApplication {
    name = "tty-idle-lock";
    runtimeInputs = [ activeTty systemd pkgs.coreutils ];
    text = builtins.readFile ./scripts/tty-idle-lock.sh;
  };
in
{
  systemd.sleep.settings.Sleep = {
    AllowSuspend = false;
    AllowHibernation = true;
  };

  services.logind.settings.Login = {
    HandlePowerKey = "hibernate";
    HandleSuspendKey = "ignore";
    HandleLidSwitch = "lock";
    HandleLidSwitchExternalPower = "lock";
    HandleLidSwitchDocked = "lock";
  };

  boot.kernelParams = [ "consoleblank=${toString idleSeconds}" ];

  systemd.tmpfiles.rules = [ "d /run/nixos-tty-lock 0700 root root -" ];

  # A bare TTY needs physlock in addition to the logind session signal.
  services.acpid = {
    enable = true;
    handlers.lid-close = {
      event = "button/lid.* close( |$)";
      action = "${systemd}/bin/systemctl start --no-block physlock.service";
    };
  };

  services.physlock = {
    enable = true;
    disableSysRq = true;
    lockOn.suspend = false;
    lockOn.hibernate = true;
  };
  systemd.services.physlock.serviceConfig.ExecCondition = "${activeTty}/bin/active-local-tty";

  systemd.services.tty-idle-lock = {
    after = [ "systemd-logind.service" "systemd-tmpfiles-setup.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${idleLock}/bin/tty-idle-lock ${toString idleSeconds}";
    };
  };

  systemd.timers.tty-idle-lock = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5s";
      OnUnitActiveSec = "5s";
      AccuracySec = "1s";
    };
  };
}
