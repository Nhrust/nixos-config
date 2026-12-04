{
  n = "nvim";
  ff = "fastfetch";
  cls = "clear";
  b = "btop";
  nv = "sudoedit";
  ns = ''sudo nixos-rebuild switch --flake "path:$HOME/nixos-config#machine"'';
  hs = ''home-manager switch --flake "path:$HOME/nixos-config#user"'';
}
