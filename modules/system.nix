# Shared by every host.
{ config, pkgs, lib, username, ... }:
let
  firstPassword = "changeme"; # fresh installs only; Setup asks for a new one

  # niri links its own libgbm, which can lag the mesa that provides the system
  # DRM drivers. A mismatch can black-screen niri when started from a TTY, so
  # build libgbm from the same mesa source the system uses.
  niriLibgbm =
    if pkgs.libgbm.version == pkgs.mesa.version then
      pkgs.libgbm
    else
      pkgs.libgbm.overrideAttrs (_: {
        version = pkgs.mesa.version;
        src = pkgs.mesa.src;
      });
in
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # `nix flake init -t my#rust` (or python, golang, c, ...) from github:khoryz666/nix-template.
  nix.registry.my.to = { type = "github"; owner = "khoryz666"; repo = "nix-template"; };
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest; # newest stable kernel; the default is the LTS one
  # A calm screen for the disk passphrase instead of boot text.
  # INTENT: looks only. If a laptop ever fails to ask for its passphrase, pick the
  # previous boot entry and remove these three lines. Esc shows the boot text.
  boot.plymouth = { enable = true; theme = "spinner"; };
  boot.kernelParams = [ "quiet" ];
  boot.consoleLogLevel = 3;

  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Kuala_Lumpur";

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" ];
    shell = pkgs.nushell;
    initialPassword = lib.mkDefault firstPassword; # applied only when the user is created
  };
  # AccountsService, which lists users in the greeter, skips shells not in /etc/shells.
  environment.shells = [ pkgs.nushell ];

  # While the password is still the first one, leave a flag that makes Setup
  # ask for a new one. Not `chage -d 0`: greetd cannot change an expired
  # password, so that would block the login. Checks the hash, so a real password
  # is never touched. The folder is the user's, so Setup clears it.
  systemd.services.first-password-flag = {
    wantedBy = [ "multi-user.target" ];
    before = [ "display-manager.service" ];
    path = [ pkgs.perl ];
    serviceConfig.Type = "oneshot";
    script = ''
      hash=$(grep '^${username}:' /etc/shadow | cut -d: -f2)
      if [ -n "$hash" ] && [ "$(perl -e 'print crypt($ARGV[0], $ARGV[1]) // ""' '${firstPassword}' "$hash")" = "$hash" ]; then
        install -d -o ${username} /run/first-password
        touch /run/first-password/${username}
      fi
    '';
  };

  programs.niri = {
    enable = true;
    useNautilus = false; # Luciole is the file chooser, see xdg.portal below
    package = pkgs.niri.override { libgbm = niriLibgbm; };
  };
  # Login screen in Noctalia's look, on greetd.
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Classic"; };
    settings.cursor.size = 24;
    passwordlessSyncUsers = [ username ]; # Noctalia copies wallpaper and colours here without a password prompt
  };
  services.pipewire = { enable = true; pulse.enable = true; };
  services.gvfs.enable = true; # trash and network places in Luciole; udisks2 for the USB plugin

  # dconf is where GTK and the accent colour keep their settings.
  # Without this the settings in modules/home.nix are written but never load.
  programs.dconf.enable = true;

  # File choosers (Luciole, gtk as fallback) and screencast/screenshot (gnome).
  # Niri does not bring portals like a full desktop does, so without these Chrome
  # and Discord cannot share a screen and apps use their own file pickers.
  xdg.portal = {
    enable = true;
    extraPortals = [ config.programs.luciole.package pkgs.xdg-desktop-portal-gtk pkgs.xdg-desktop-portal-gnome ];
    # Set for niri, because the niri module has its own list and that one wins.
    # The gnome portal stays: niri needs it to share the screen.
    config.niri = {
      "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "luciole" "gtk" ];
      "org.freedesktop.impl.portal.Secret" = lib.mkForce "none";
    };
  };

  # File manager, Win+E. Noctalia's sibling, themed by it.
  programs.luciole.enable = true;

  # Formats USB drives and writes ISOs to them ("Restore Disk Image"). Mount and
  # eject stay in the USB plugin and Luciole.
  programs.gnome-disks.enable = true;

  # No keyring. The niri module turns GNOME Keyring on, so it is turned off here.
  # INTENT: it kept its own copy of the login password, and asked for the old one
  # at every login after a change. The disk is encrypted, so apps keep their
  # sign-ins in plain files in the home folder. The cost, accepted for that: any
  # program running as the user can read them. Each app that would ask for a
  # keyring is told not to: Chrome (software.nix), VSCodium and Noctalia
  # (home.nix, ../noctalia/config.toml), gh (../bin/setup.sh).
  services.gnome.gnome-keyring.enable = false;

  # Prebuilt binaries (VS Code extensions, vendored tools) expect a standard
  # FHS loader path that NixOS does not have.
  programs.nix-ld.enable = true;

  # Firmware NixOS does not ship by default (wifi, Bluetooth) and fwupd for
  # ThinkPad firmware updates, as on Mint.
  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;
  # Fingerprint for sudo, admin prompts and Noctalia's lock screen, once a
  # finger is added (Setup or Settings). The login screen keeps the password,
  # so a finger alone never opens a laptop that was logged out. greetd runs
  # login's stack, and Noctalia's lock gets its own (see below). passwd skips
  # the finger too: Setup answers its questions, and it would wait for a touch.
  services.fprintd.enable = true;
  # Lenovo's driver for the Elan reader in the ThinkPad E14 and E15 (04f3:0c4b).
  # The built-in one takes it for a swipe reader and loses the connection.
  services.fprintd.tod = { enable = true; driver = pkgs.libfprint-2-tod1-elan; };
  security.pam.services.login.fprintAuth = false;
  security.pam.services.passwd.fprintAuth = false;
  security.pam.services.noctalia-lock = { };

  # Pairing and Wi-Fi passwords go through Noctalia's own agents and panels.
  hardware.bluetooth.enable = true;

  # Desktop shell: bar, launcher, notifications, OSD, lock, idle, night light,
  # clipboard history, polkit prompts. Started by niri; config in ../noctalia.
  programs.noctalia = {
    enable = true;
    # 5.7.0 (as in nixos-unstable) for plugin API 60: our desk plugin needs 57
    # (key repeat in panels). Drop this once nixpkgs here has 5.7.0 or newer.
    # The lock screen checks passwords against the noctalia-lock PAM service
    # (default: login), so it can take a fingerprint while login does not.
    package = (
      if lib.versionAtLeast pkgs.noctalia.version "5.7.0" then
        pkgs.noctalia
      else
        pkgs.noctalia.overrideAttrs (old: {
          version = "5.7.0";
          src = old.src.override {
            tag = "v5.7.0";
            hash = "sha256-cYii5OGvs1KscSM72T1zr0BuTxSM6OyaRiGtIzCTwxs=";
          };
          patches = [ ]; # nixpkgs' patches are for its older version; 5.7.0 already has them
          disabledTests = (old.disabledTests or [ ]) ++ [ "noctalia:plugin_file_cache" ]; # broken in 5.7.0
        })
    ).overrideAttrs (old: { mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Dpam_service=noctalia-lock" ]; });
  };

  # Win alone opens Open; held with another key it is still Win. niri cannot bind
  # a lone modifier, so a tap sends F18, which niri/config.kdl knows as XF86Launch9.
  services.keyd = {
    enable = true;
    keyboards.default.settings = {
      # shortcut: keyd does not see the mouse, so a Win+drag or Win+scroll shorter
      # than this also opens Open. Lower it if that happens.
      global.overload_tap_timeout = 300; # ms
      main.leftmeta = "overload(meta, f18)";
      main.capslock = "overload(meta, f18)"; # a second Win, in easier reach
    };
  };

  # Laptop power, as on Mint: power profiles and battery info.
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # GitHub's host key, so the first git clone over SSH asks nothing.
  programs.ssh.knownHosts."github.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

  # CUPS, with avahi so network printers appear in the add-printer dialog.
  services.printing.enable = true;
  services.avahi = { enable = true; nssmdns4 = true; };

  # Weekly cleanup. Updates are manual: Settings > Updates.
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 14d"; };
  nix.optimise.automatic = true;

  environment.variables.EDITOR = "hx";

  environment.systemPackages = with pkgs; [
    git
    helix
    # programs the niri binds call
    ghostty
    # gdbus, which Noctalia's USB plugin calls to talk to udisks2
    glib.bin
    # `magick`, which opencode's pdf skill uses to crop page images
    imagemagick
    # niri starts this on demand for X11-only apps (Steam, games); no X server otherwise
    xwayland-satellite
  ];

  # Wayland only: no X server. Make apps pick their native Wayland backend.
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1"; # Chromium/Electron: Chrome, VSCodium, Discord, Obsidian, draw.io
    QT_QPA_PLATFORM = "wayland;xcb"; # Qt: Telegram, OBS, Zoom; xcb only if Wayland fails
    SDL_VIDEODRIVER = "wayland,x11";
    _JAVA_AWT_WM_NONREPARENTING = "1"; # Java GUIs under xwayland-satellite
  };

  system.stateVersion = "26.11";
}
