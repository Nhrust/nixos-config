{
  hostName = "pc";
  username = "alice";
  consoleFont = "ter-116n";
  git = {
    name = "";
    email = "";
  };

  extraGroups = [ "wheel" "networkmanager" ];
  efiCanTouchVariables = true;
  systemStateVersion = "26.11";
  homeStateVersion = "26.11";
}
