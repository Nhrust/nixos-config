{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "home-nixpkgs";
    };
  };

  outputs = { nixpkgs, home-nixpkgs, home-manager, ... }:
    let
      system = "x86_64-linux";
      machine = import ./system/machine.nix;
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      nixosConfigurations.machine = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit machine; };
        modules = [ ./system/configuration.nix ];
      };

      homeConfigurations.user = home-manager.lib.homeManagerConfiguration {
        pkgs = home-nixpkgs.legacyPackages.${system};
        extraSpecialArgs = { inherit machine; };
        modules = [ ./home/home.nix ];
      };

      packages.${system}.home-manager = home-manager.packages.${system}.home-manager;

      devShells.${system}.default = pkgs.mkShell {
        packages = [ pkgs.git ];
      };
    };
}
