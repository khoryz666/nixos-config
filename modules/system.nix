# Shared by every host.
{ config, pkgs, lib, username, ... }:
let
  firstPassword = "changeme"; # fresh installs only; Setup asks for a new one
in
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  # `nix flake init -t my#rust` (or python, golang, c, ...) from github:khoryz666/nix-template.
  nix.registry.my.to = { type = "github"; owner = "khoryz666"; repo = "nix-template"; };
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 3; # seconds; an arrow key stops the countdown, Enter skips it
  boot.kernelPackages = pkgs.linuxPackages_latest; # newest stable kernel; the default is the LTS one
  # A calm screen for the disk passphrase instead of boot text.
  # INTENT: looks only. If a laptop ever fails to ask for its passphrase, pick the
  # previous boot entry and remove these lines, down to consoleLogLevel. Esc shows the boot text.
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
  };
  # Login screen in Noctalia's look, on greetd.
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = { package = pkgs.bibata-cursors; name = "Bibata-Modern-Classic"; };
    settings.cursor.size = 24;
    passwordlessSyncUsers = [ username ]; # Noctalia copies wallpaper and colours here without a password prompt
  };
  # The login screen comes as soon as it can. greetd's own type, idle, first waits
  # up to 5 s for every other service. NetworkManager counts as started at once,
  # because logins wait for that too, but not for a connection.
  systemd.services.greetd.serviceConfig.Type = lib.mkForce "simple";
  systemd.services.NetworkManager.serviceConfig.Type = "exec";
  security.rtkit.enable = true; # realtime audio scheduling for PipeWire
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
  # keyring is told not to: Chrome (software.nix), Noctalia
  # (../noctalia/config.toml), gh (../bin/setup.sh).
  services.gnome.gnome-keyring.enable = false;

  # Prebuilt binaries (language servers Zed downloads, vendored tools) expect a standard
  # FHS loader path that NixOS does not have.
  programs.nix-ld.enable = true;

  # Firmware NixOS does not ship by default (wifi, Bluetooth) and fwupd for
  # ThinkPad firmware updates, as on Mint.
  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;
  # Fingerprint for sudo, admin prompts and Noctalia's lock screen, once a
  # finger is added (Setup or Settings). The login screen keeps the password,
  # so a finger alone never opens a laptop that was logged out. greetd runs
  # login's stack. Noctalia's lock screen talks to the reader itself. passwd skips
  # the finger too: Setup answers its questions, and it would wait for a touch.
  services.fprintd.enable = true;
  security.pam.services.login.fprintAuth = false;
  security.pam.services.passwd.fprintAuth = false;

  # Pairing and Wi-Fi passwords go through Noctalia's own agents and panels.
  hardware.bluetooth.enable = true;

  # Desktop shell: bar, launcher, notifications, OSD, lock, idle, night light,
  # clipboard history, polkit prompts. Started by niri; config in ../noctalia.
  programs.noctalia.enable = true;

  # Nix does not read these files, so without this a typo in them would build, be
  # sent, and take the keys or the panels away. bin/save.sh reads the "broken:" line.
  system.checks = [
    (pkgs.runCommand "desktop-config" {
      nativeBuildInputs = [ config.programs.niri.package config.programs.noctalia.package config.programs.luciole.package pkgs.luau ];
    } ''
      broken() { echo "broken: $1"; exit 1; }
      # explain <prefix> <sed> <fallback place> <fallback text>: show the tool's output
      # and stop at its first error, which <sed> turns into "LINE: MESSAGE".
      # INTENT: one way to read every tool's error, so each reports as bin/save.sh expects.
      explain() {
        cat $TMPDIR/out
        msg=$(sed -nE "$2" $TMPDIR/out | head -n1)
        broken "$1''${msg:-$3: $(grep -m1 -E '\S' $TMPDIR/out || echo "$4")}"
      }
      export HOME=$TMPDIR
      # niri marks the bad line with a dot on the line after it.
      niri validate -c ${../niri/config.kdl} > $TMPDIR/out 2>&1 || { cat $TMPDIR/out
        broken "niri/config.kdl:$(awk '$2 == "│" { n = $1 } $1 == "·" { exit } END { print n + 0 }' $TMPDIR/out): niri does not understand this line."; }
      noctalia config validate ${../noctalia/config.toml} > $TMPDIR/out 2>&1 ||
        explain noctalia/config.toml: 's/^ERROR [^:]*:([0-9]+):[0-9]+: /\1: /p' 0 'invalid config'
      luciole config validate ${../luciole/config.toml} > $TMPDIR/out 2>&1 ||
        explain luciole/config.toml: 's/^luciole: [^:]*:([0-9]+):[0-9]+: /\1: /p' 0 'invalid config'
      cd ${../noctalia/plugins}
      luau='s/^(\.\/)?([^(]*)\(([0-9]+),[0-9]+\): /\2:\3: /p' # file(line,col): to file:line:
      files=$(find * -name '*.luau')
      for file in $files; do
        luau-compile --null "$file" > $TMPDIR/out 2>&1 || explain noctalia/plugins/ "$luau" "$file:0" 'compile error'
      done
      # Catches undefined globals and scope errors that luau-compile allows.
      luau-analyze $files > $TMPDIR/out 2>&1 || explain noctalia/plugins/ "$luau" desk/plugin.toml:0 'analysis error'
      touch $out
    '')
  ];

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

  # Weekly cleanup. The weekly update is in ./home.nix.
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 14d"; };
  nix.optimise.automatic = true;

  environment.variables.EDITOR = "hx";

  # One family for the desktop and one for code, which the panels and the terminal
  # are drawn with, so the VM has them too. Plex is drawn to be read at small sizes,
  # and its plain shapes sit well beside Noto's Chinese (chinese.nix).
  fonts.packages = [ (pkgs.ibm-plex.override { families = [ "sans" ]; }) pkgs.jetbrains-mono ];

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
    NIXOS_OZONE_WL = "1"; # Chromium/Electron: Chrome, Discord, Obsidian, draw.io
    QT_QPA_PLATFORM = "wayland;xcb"; # Qt: Telegram, OBS, Zoom; xcb only if Wayland fails
    SDL_VIDEODRIVER = "wayland,x11";
    _JAVA_AWT_WM_NONREPARENTING = "1"; # Java GUIs under xwayland-satellite
    STEAM_FORCE_DESKTOPUI_SCALING = "1.25"; # same as `scale` in niri/config.kdl
  };

  system.stateVersion = "26.11";
}
