{
  description = "My NixOS laptop";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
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
    luciole = {
      url = "github:noctalia-dev/luciole"; # file manager, not in nixpkgs yet
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Flathub's recipe for Zotero names the newest version. See pkgs/zotero.nix.
    zotero-flathub = { url = "github:flathub/org.zotero.Zotero"; flake = false; };
    noctalia-plugins = { url = "github:noctalia-dev/community-plugins"; flake = false; };
    ponytail = { url = "github:DietrichGebert/ponytail"; flake = false; };
    open-artifacts-agy = { url = "github:openartifactsai/open-artifacts-agy"; flake = false; };
    ytcut = {
      url = "github:khoryz666/ytcut"; # our own terminal music player
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nixos-hardware, luciole, ytcut, zotero-flathub, noctalia-plugins, ponytail, open-artifacts-agy, ... }:
    let
      username = "hongye";
      github = "khoryz666/nixos-config"; # where this repository lives; yours, if you copied it
      # The desktop itself, and what the laptop or the VM adds to it.
      system = hostName: modules: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit nixos-hardware username zotero-flathub; };
        modules = modules ++ [
          ./modules/system.nix
          luciole.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            networking.hostName = hostName;
            nixpkgs.overlays = [ ytcut.overlays.default ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-bak";
            home-manager.users.${username} = ./modules/home.nix;
            home-manager.extraSpecialArgs = {
              inherit github noctalia-plugins ponytail open-artifacts-agy;
              # The commit this system is built from, for the first ~/nixos-config checkout.
              sourceRev = self.rev or self.dirtyRev or "";
            };
          }
        ];
      };
    in
    {
      # Named after networking.hostName, which is how `save` finds it.
      nixosConfigurations.thinkpad = system "thinkpad" [
        ./modules/laptop.nix
        ./modules/bedtime.nix
        ./modules/chinese.nix
        ./modules/software.nix
        ./modules/reset.nix
        disko.nixosModules.disko
      ];
      # `nix run .#vm`: the same desktop in a window. See modules/vm.nix.
      nixosConfigurations.vm = system "vm" [ ./modules/vm.nix ];
      packages.x86_64-linux.vm = self.nixosConfigurations.vm.config.system.build.vm;

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

      # `nix run github:khoryz666/nixos-config` in the NixOS installer. FLAKE names
      # this very commit, so what is installed is what was downloaded.
      packages.x86_64-linux.default = nixpkgs.legacyPackages.x86_64-linux.writeShellApplication {
        name = "install";
        runtimeInputs = with nixpkgs.legacyPackages.x86_64-linux; [ coreutils curl gnugrep gnused gum jq util-linux btrfs-progs nixos-install-tools ]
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
