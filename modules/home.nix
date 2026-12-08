# Home Manager for hongye. Links files from the app folders in this repo.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ pkgs, ... }:
{
  imports = [ ../nautilus/home.nix ];

  xdg.configFile = {
    "git/config".source = ../git/config;
    "helix/config.toml".source = ../helix/config.toml;
    "helix/languages.toml".source = ../helix/languages.toml;
    "nushell/config.nu".source = ../nushell/config.nu;
    "niri/config.kdl".source = ../niri/config.kdl;
    "opencode/opencode.json".source = ../opencode/opencode.json;
    "opencode/cli.json".source = ../opencode/cli.json;
    "opencode/agents".source = ../opencode/agents;
    "opencode/commands".source = ../opencode/commands;
    "opencode/skills".source = ../opencode/skills;
    "wezterm/wezterm.lua".source = ../wezterm/wezterm.lua;
    "waybar/config.jsonc".source = ../waybar/config.jsonc;
    "waybar/style.css".source = ../waybar/style.css;
    "fuzzel/fuzzel.ini".source = ../fuzzel/fuzzel.ini;
    "swaylock/config".source = ../swaylock/config;
  };

  # Scripts from ../bin, with their tools pinned so they work on a fresh install.
  home.packages = [
    pkgs.opencode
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
