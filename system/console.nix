{ machine, pkgs, ... }:

let
  locale = "en_US.UTF-8";
in
{
  time.timeZone = "Europe/Moscow";

  i18n = {
    defaultLocale = locale;
    supportedLocales = [ "en_US.UTF-8/UTF-8" ];
    extraLocaleSettings = {
      LC_ADDRESS = locale;
      LC_COLLATE = locale;
      LC_CTYPE = locale;
      LC_IDENTIFICATION = locale;
      LC_MEASUREMENT = locale;
      LC_MESSAGES = locale;
      LC_MONETARY = locale;
      LC_NAME = locale;
      LC_NUMERIC = locale;
      LC_PAPER = locale;
      LC_TELEPHONE = locale;
      LC_TIME = locale;
    };
  };

  console = {
    keyMap = "us";
    font = machine.consoleFont or "ter-116n";
    earlySetup = true;
    colors = (import ./palette.nix).console;
    packages = [ pkgs.terminus_font ];
  };
}
