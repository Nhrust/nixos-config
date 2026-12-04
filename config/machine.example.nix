{
  hostName = "pc";
  username = "alice";
  consoleFont = "ter-116n";
  git = {
    name = "";
    email = "";
  };

  extraGroups = [ "wheel" "networkmanager" ];
  efiCanTouchVariables = false;

  # A single configured disk swap is detected automatically.
  # resumeDevice = "/dev/vg/swap";

  # Optional for the ASUS Zenbook. Leave unset on other hardware.
  # earlyKeyboardBacklight = {
  #   module = "asus_nb_wmi";
  #   device = "asus::kbd_backlight";
  #   level = 1;
  # };
  systemStateVersion = "26.11";
  homeStateVersion = "26.11";
}
