{
  n = "nvim";
  ff = "fastfetch";
  cls = "clear";
  b = "btop";
  nv = "sudoedit";
  ns = "sudo nixos-rebuild switch --flake 'path:/etc/nixos#machine' && sudo /run/current-system/sw/bin/prune-generations system";
  hs = "home-manager switch --flake 'path:/etc/nixos#user' && /run/current-system/sw/bin/prune-generations home";
}
