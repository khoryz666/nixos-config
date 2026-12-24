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
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";
    luciole = {
      url = "github:noctalia-dev/luciole"; # file manager, not in nixpkgs yet
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ytcut = {
      url = "github:khoryz666/ytcut"; # our own terminal music player
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nixos-hardware, nix-flatpak, luciole, ytcut, ... }:
    let
      username = "hongye";
      github = "khoryz666/nixos-config"; # where this repository lives; yours, if you copied it
      mkHost = host: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit nixos-hardware username; };
        modules = [
          ./hosts/${host}
          ./modules/system.nix
          ./modules/chinese.nix
          ./modules/software.nix
          ./modules/reset.nix
          disko.nixosModules.disko
          nix-flatpak.nixosModules.nix-flatpak
          luciole.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            networking.hostName = host; # lets `nixos-rebuild --flake .` find it
            nixpkgs.overlays = [ ytcut.overlays.default ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-bak";
            home-manager.users.${username} = ./modules/home.nix;
            # The commit this system is built from, for the first ~/nixos-config checkout.
            home-manager.extraSpecialArgs.sourceRev = self.rev or self.dirtyRev or "";
            home-manager.extraSpecialArgs.github = github;
            home-manager.extraSpecialArgs.host = host; # picks hosts/<host>/niri-output.kdl
          }
        ];
      };
    in
    {
      nixosConfigurations.thinkpad = mkHost "thinkpad";
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;

      # `nix run github:khoryz666/nixos-config` in the NixOS installer. FLAKE names
      # this very commit, so what is installed is what was downloaded.
      packages.x86_64-linux.default = nixpkgs.legacyPackages.x86_64-linux.writeShellApplication {
        name = "install";
        runtimeInputs = with nixpkgs.legacyPackages.x86_64-linux; [ curl gum jq util-linux btrfs-progs gnused nixos-install-tools ]
          ++ [ disko.packages.x86_64-linux.disko ];
        runtimeEnv = {
          SOURCE = "${self}";
          LOGIN = username;
          FLAKE = if self ? rev then "github:${github}/${self.rev}" else "${self}";
        };
        text = builtins.readFile ./bin/install.sh;
      };
    };
}
