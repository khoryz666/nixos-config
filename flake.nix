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
    # Scripts for opencode's docx, pdf, pptx and xlsx skills. See modules/home.nix.
    anthropic-skills = { url = "github:anthropics/skills"; flake = false; };
    # Flathub's recipe for Zotero names the newest version. See pkgs/zotero.nix.
    zotero-flathub = { url = "github:flathub/org.zotero.Zotero"; flake = false; };
    noctalia-plugins = { url = "github:noctalia-dev/community-plugins"; flake = false; };
    ytcut = {
      url = "github:khoryz666/ytcut"; # our own terminal music player
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, disko, nixos-hardware, luciole, ytcut, anthropic-skills, zotero-flathub, noctalia-plugins, ... }:
    let
      username = "hongye";
      github = "khoryz666/nixos-config"; # where this repository lives; yours, if you copied it
    in
    {
      # Named after networking.hostName, which is how `save` finds it.
      nixosConfigurations.thinkpad = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit nixos-hardware username zotero-flathub; };
        modules = [
          ./modules/laptop.nix
          ./modules/system.nix
          ./modules/chinese.nix
          ./modules/software.nix
          ./modules/reset.nix
          disko.nixosModules.disko
          luciole.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            networking.hostName = "thinkpad";
            nixpkgs.overlays = [ ytcut.overlays.default ];
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-bak";
            home-manager.users.${username} = ./modules/home.nix;
            home-manager.extraSpecialArgs = {
              inherit github anthropic-skills noctalia-plugins;
              # The commit this system is built from, for the first ~/nixos-config checkout.
              sourceRev = self.rev or self.dirtyRev or "";
            };
          }
        ];
      };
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
