{ machine, ... }:

{
  services.openssh = {
    enable = true;
    ports = [ 9728 ];
    openFirewall = false;
    allowSFTP = true;

    settings = {
      AllowUsers = [ machine.username ];
      PermitRootLogin = "no";
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PubkeyAuthentication = false;
    };
  };
}
