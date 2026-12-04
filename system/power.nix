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
}
