{ pkgs, ... }:

{
  imports = [
    ./brightnessctl/brightnessctl-udev.nix
    ./networkmanager/networkmanager.nix
    ./openssh/openssh.nix
    ./tailscale/tailscale.nix
  ];

  environment.systemPackages = (import ../../config/packages.nix pkgs).system;
}
