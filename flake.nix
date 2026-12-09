{
  description = "My NixOS machines";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs"; # one nixpkgs, updated only through flake.lock
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nixos-hardware, ... }:
    let
      username = "hongye";
      mkHost = host: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit nixos-hardware username; };
        modules = [
          ./hosts/${host}
          ./modules/system.nix
          ./modules/chinese.nix
          ./modules/software.nix
          disko.nixosModules.disko
          home-manager.nixosModules.home-manager
          {
            networking.hostName = host; # lets `nixos-rebuild --flake .` find it
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-bak";
            home-manager.users.${username} = ./modules/home.nix;
            # The commit this system is built from, for the first ~/nixos-config checkout.
            home-manager.extraSpecialArgs.sourceRev = self.rev or self.dirtyRev or "";

            # Daily update from the deploy branch, which CI advances only after
            # the configuration evaluates. flake.lock is committed, so every
            # machine builds the same inputs.
            system.autoUpgrade = {
              enable = true;
              flake = "github:khoryz666/nixos-config/deploy#${host}";
              dates = "daily";
              randomizedDelaySec = "45min";
            };
          }
        ];
      };
    in
    {
      nixosConfigurations.thinkpad = mkHost "thinkpad";
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
    };
}
