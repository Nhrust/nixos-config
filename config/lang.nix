let
  locale = "en_US.UTF-8";
in
{
  timeZone = "Europe/Moscow";
  keyMap = "us";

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
}
