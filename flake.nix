{
  description = "My NixOS machines";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nixos-hardware, ... }:
    let
      mkHost = host: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit nixos-hardware; };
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
            home-manager.users.hongye = ./modules/home.nix;
            # The commit this system is built from, for the first ~/nixos-config checkout.
            home-manager.extraSpecialArgs.sourceRev = self.rev or self.dirtyRev or "";

            # Daily update: rebuild the pushed configuration with the latest
            # stable nixpkgs (the lock file is rebuilt in memory, never committed).
            # Home Manager is part of the system, so user apps update too.
            system.autoUpgrade = {
              enable = true;
              flake = "github:khoryz666/nixos-config#${host}";
              flags = [ "--recreate-lock-file" "--no-write-lock-file" ];
              dates = "daily";
              randomizedDelaySec = "45min";
            };
          }
        ];
      };
    in
    {
      nixosConfigurations.thinkpad = mkHost "thinkpad";
    };
}
