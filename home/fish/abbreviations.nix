{
  n = "nvim";
  ff = "fastfetch";
  cls = "clear";
  b = "btop";
  nv = "sudoedit";
  ns = "sudo nixos-rebuild switch --flake 'path:/etc/nixos#machine'";
  hs = "home-manager switch --flake 'path:/etc/nixos#user'";
}
