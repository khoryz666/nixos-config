# Home Manager for hongye. Links the app config files to the checkout in
# ~/nixos-config, not to the read-only Nix store, so every edit (by hand or by
# the app) is a git change that config-sync commits and pushes at shutdown.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ config, pkgs, lib, sourceRev, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";
  link = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
  config-sync = pkgs.writeShellApplication {
    name = "config-sync"; # see ../bin/config-sync.sh; nix comes from the system
    runtimeInputs = with pkgs; [ git openssh coreutils gnugrep gawk gnused flatpak dconf libnotify pipx rustup ];
    text = builtins.readFile ../bin/config-sync.sh;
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
    "waybar/config.jsonc"
    "waybar/style.css"
    "fuzzel/fuzzel.ini"
    "swaylock/config"
  ] (path: { source = link path; });

  # The links above need the checkout, so a new machine gets one straight away:
  # a copy of the repo this system was built from, without network. config-sync
  # attaches it to the GitHub history once online (see .git/adopt there).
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

  # Login: attach the checkout to GitHub, reinstall recorded tools, report a
  # failed last push. Shutdown or logout: record, commit, check, pull, push.
  systemd.user.services.config-sync = {
    Unit = { Description = "Sync ~/nixos-config with GitHub"; After = [ "network-online.target" ]; };
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${config-sync}/bin/config-sync login";
      ExecStop = "${config-sync}/bin/config-sync push";
      TimeoutStartSec = "30min"; # restoring a Rust toolchain can take a while
      TimeoutStopSec = "150s"; # the user manager allows 180s, see system.nix
    };
    Install.WantedBy = [ "default.target" ];
  };

  # Scripts from ../bin, with their tools pinned so they work on a fresh install.
  home.packages = [
    pkgs.opencode
    config-sync
    (pkgs.writeShellApplication {
      name = "welcome"; # first-login setup, started by niri
      runtimeInputs = with pkgs; [ zenity wezterm networkmanager blueman gh opencode claude-code rustup util-linux ];
      text = builtins.readFile ../bin/welcome.sh;
    })
    (pkgs.writeShellApplication {
      name = "settings"; # control panel, Super+X
      runtimeInputs = with pkgs; [
        zenity wezterm networkmanager blueman pavucontrol wdisplays system-config-printer
        gnome-disk-utility power-profiles-daemon gnome-software flatpak gh git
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
      runtimeInputs = with pkgs; [ swaybg curl jq procps findutils coreutils ];
      text = builtins.readFile ../bin/wallpaper.sh;
    })
    (pkgs.writeShellApplication {
      name = "power-menu";
      runtimeInputs = with pkgs; [ fuzzel swaylock ];
      text = builtins.readFile ../bin/power-menu.sh;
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

  # A bare compositor has none of these: password prompts for admin actions
  # (virt-manager, mounting disks), desktop notifications, the Bluetooth applet.
  services.polkit-gnome.enable = true;
  services.blueman-applet.enable = true;
  # Volume and brightness popup for the media keys (niri binds call swayosd-client).
  services.swayosd.enable = true;
  services.mako = {
    enable = true;
    settings = {
      font = "DejaVu Sans 11";
      background-color = "#0f1419";
      text-color = "#bfbdb6";
      border-color = "#e6b450";
      border-radius = 6;
      default-timeout = 8000;
    };
  };

  # Flatpak apps installed with --user update daily; system ones in software.nix.
  systemd.user.services.flatpak-update = {
    Unit.Description = "Update user Flatpak apps";
    Service = { Type = "oneshot"; ExecStart = "${pkgs.flatpak}/bin/flatpak update --user --noninteractive --assumeyes"; };
  };
  systemd.user.timers.flatpak-update = {
    Timer = { OnCalendar = "daily"; Persistent = true; RandomizedDelaySec = "1h"; };
    Install.WantedBy = [ "timers.target" ];
  };

  # ~/Downloads, ~/Documents and friends exist from the first login.
  xdg.userDirs = { enable = true; createDirectories = true; };

  # direnv + nix-direnv. The nushell hook lives in ../nushell/config.nu because
  # Home Manager does not manage nushell here.
  programs.direnv = { enable = true; nix-direnv.enable = true; };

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
