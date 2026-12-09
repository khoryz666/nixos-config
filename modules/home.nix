# Home Manager for the user. Links the app config files to the checkout in
# ~/nixos-config, not to the read-only Nix store, so every edit (by hand or by
# the app) is a git change. Super+Shift+S commits, pushes and rebuilds.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ config, pkgs, lib, sourceRev, host, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";
  link = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
  apply = pkgs.writeShellApplication {
    name = "apply"; # Super+Shift+S, see ../bin/apply.sh
    runtimeInputs = with pkgs; [ git openssh gnugrep coreutils ];
    text = builtins.readFile ../bin/apply.sh;
  };
  # Login: attach the checkout made below to GitHub history.
  checkout = pkgs.writeShellApplication {
    name = "checkout"; # see ../bin/checkout.sh
    runtimeInputs = with pkgs; [ git openssh coreutils ];
    text = builtins.readFile ../bin/checkout.sh;
  };
in
{
  imports = [ ../nautilus/home.nix ];

  xdg.configFile = lib.genAttrs [
    "git/config"
    "helix/config.toml"
    "helix/languages.toml"
    "nushell/config.nu"
    "niri/config.kdl"
    "opencode/opencode.json"
    "opencode/cli.json"
    "opencode/agents"
    "opencode/commands"
    "opencode/skills"
    "wezterm/wezterm.lua"
    "noctalia/config.toml"
  ] (path: { source = link path; }) // {
    # Display settings for this machine, included by ../niri/config.kdl.
    "niri/outputs.kdl".source = link "hosts/${host}/niri-output.kdl";
    # VSCodium writes through these links, so edits are git changes.
    "VSCodium/User/settings.json".source = link "vscodium/settings.json";
    "VSCodium/User/keybindings.json".source = link "vscodium/keybindings.json";
  };

  # Settings changed in Noctalia's window go to ~/.local/state. Linking the file
  # makes Noctalia write through it, so every change is a git change.
  xdg.stateFile."noctalia/settings.toml".source = link "noctalia/settings.toml";

  # The links above need the checkout, so a new machine gets one straight away:
  # a copy of the repo this system was built from, without network. The login
  # service attaches it to the GitHub history once online (see .git/adopt).
  home.activation.nixosConfigCheckout = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
    if [ ! -e "${repo}" ]; then
      run cp -r --preserve=mode ${../.} "${repo}"
      run chmod -R u+w "${repo}"
      run rm -rf "${repo}/.git" # some flake sources carry one; start clean
      run ${pkgs.git}/bin/git -C "${repo}" init -q -b main
      run ${pkgs.git}/bin/git -C "${repo}" remote add origin https://github.com/khoryz666/nixos-config.git
      run ${pkgs.git}/bin/git -C "${repo}" config remote.origin.pushurl git@github.com:khoryz666/nixos-config.git
      echo "${lib.removeSuffix "-dirty" sourceRev}" | run ${pkgs.coreutils}/bin/tee "${repo}/.git/adopt" >/dev/null
    fi
  '';

  # Login: attach the checkout to GitHub history. Nothing is pushed or
  # installed without Super+Shift+S.
  systemd.user.services.nixos-config-checkout = {
    Unit = { Description = "Attach ~/nixos-config to GitHub"; After = [ "network-online.target" ]; };
    Service = { Type = "oneshot"; RemainAfterExit = true; ExecStart = "${checkout}/bin/checkout"; };
    Install.WantedBy = [ "default.target" ];
  };

  # Scripts from ../bin, with their tools pinned so they work on a fresh install.
  home.packages = [
    pkgs.opencode
    apply
    (pkgs.writeShellApplication {
      name = "backup-setup"; # first USB restic backup, started by Welcome
      runtimeInputs = with pkgs; [ coreutils util-linux ];
      text = builtins.readFile ../bin/backup-setup.sh;
    })
    (pkgs.writeShellApplication {
      name = "welcome"; # first-login setup, started by niri
      runtimeInputs = with pkgs; [ zenity wezterm networkmanager blueman gh opencode claude-code util-linux xdg-utils ];
      text = builtins.readFile ../bin/welcome.sh;
    })
    (pkgs.writeShellApplication {
      name = "settings"; # control panel, Super+X
      runtimeInputs = with pkgs; [
        zenity wezterm networkmanager blueman pavucontrol wdisplays system-config-printer
        gnome-disk-utility power-profiles-daemon
      ];
      text = builtins.readFile ../bin/settings.sh;
    })
    (pkgs.writeShellApplication {
      name = "shortcuts"; # searchable list of every niri shortcut, Super+Shift+/
      runtimeInputs = with pkgs; [ zenity gawk ];
      text = builtins.readFile ../bin/shortcuts.sh;
    })
    (pkgs.writeShellApplication {
      name = "wallpaper"; # random calm 4K wallpaper at login
      runtimeInputs = with pkgs; [ curl jq findutils coreutils ]; # noctalia comes from the system
      text = builtins.readFile ../bin/wallpaper.sh;
    })
  ];
  xdg.desktopEntries.settings = {
    name = "Settings";
    comment = "Wi-Fi, Bluetooth, sound, displays, updates and more";
    exec = "settings";
    icon = "preferences-system";
  };
  xdg.desktopEntries.welcome = {
    name = "Welcome";
    comment = "Set up Wi-Fi, Bluetooth, GitHub, AI tools and apps";
    exec = "welcome --all";
    icon = "preferences-system";
  };

  # ~/Downloads, ~/Documents and friends exist from the first login.
  xdg.userDirs = { enable = true; createDirectories = true; };

  # direnv + nix-direnv. The nushell hook lives in ../nushell/config.nu because
  # Home Manager does not manage nushell here.
  programs.direnv = { enable = true; nix-direnv.enable = true; };

  # VSCodium settings and keybindings are plain files in ../vscodium, linked
  # below so an edit in the app is a git change. Extensions go in
  # programs.vscodium.profiles.default.extensions as nixpkgs packages.
  programs.vscodium = {
    enable = true;
    profiles.default = {
      userSettings = { }; # empty: the linked files below are the source
      keybindings = [ ];
      extensions = [ ];
    };
  };

  # ayu is dark: dark GTK 3 theme, libadwaita dark mode, yellow accent (#e6b450).
  gtk = {
    enable = true;
    theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
  };
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    accent-color = "yellow";
  };
  # No beeps for errors and dialogs, same as Mint.
  dconf.settings."org/gnome/desktop/sound".event-sounds = false;

  # Mint's cursor theme and size.
  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
  };

  home.stateVersion = "26.11";
}
