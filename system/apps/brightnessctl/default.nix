{ pkgs, ... }:

{ services.udev.packages = [ pkgs.brightnessctl ]; }
