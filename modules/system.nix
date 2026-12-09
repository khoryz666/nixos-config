# Shared by every host.
{ pkgs, lib, username, ... }:
let
  firstPassword = "changeme"; # fresh installs only; GDM forces a new one at first login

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
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Kuala_Lumpur";

  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" ];
    shell = pkgs.nushell;
    initialPassword = lib.mkDefault firstPassword; # applied only when the user is created
  };
  # GDM hides users whose shell is not listed in /etc/shells.
  environment.shells = [ pkgs.nushell ];

  # While the password is still the first one, mark it expired so the next
  # login asks for a new one. Checks the hash, so a real password is never touched.
  systemd.services.expire-first-password = {
    wantedBy = [ "multi-user.target" ];
    before = [ "display-manager.service" ];
    path = [ pkgs.perl pkgs.shadow ];
    serviceConfig.Type = "oneshot";
    script = ''
      hash=$(grep '^${username}:' /etc/shadow | cut -d: -f2)
      if [ -n "$hash" ] && [ "$(perl -e 'print crypt($ARGV[0], $ARGV[1]) // ""' '${firstPassword}' "$hash")" = "$hash" ]; then
        chage -d 0 ${username}
      fi
    '';
  };

  programs.niri = {
    enable = true;
    package = pkgs.niri.override { libgbm = niriLibgbm; };
  };
  services.displayManager.gdm.enable = true;
  services.pipewire = { enable = true; pulse.enable = true; };
  services.gvfs.enable = true; # trash, MTP and network places in Nautilus

  # dconf is where Nautilus, GTK and the accent colour keep their settings.
  # Without this the settings in modules/home.nix are written but never load.
  programs.dconf.enable = true;

  # File choosers (gtk) and screencast/screenshot (gnome). Niri does not bring
  # portals like a full desktop does, so without these Chrome and Discord cannot
  # share a screen and apps use their own file pickers.
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk pkgs.xdg-desktop-portal-gnome ];
    config.common.default = [ "gnome" "gtk" ];
  };

  # Chrome, VSCodium and Telegram keep saved passwords in the login keyring.
  services.gnome.gnome-keyring.enable = true;

  # Prebuilt binaries (VS Code extensions, vendored tools) expect a standard
  # FHS loader path that NixOS does not have.
  programs.nix-ld.enable = true;

  # Firmware NixOS does not ship by default (wifi, Bluetooth) and fwupd for
  # ThinkPad firmware updates, as on Mint.
  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;
  hardware.bluetooth.enable = true;
  # blueman-manager for Settings and Welcome; Wi-Fi and Bluetooth menus are in Noctalia's bar.
  services.blueman.enable = true;

  # Desktop shell: bar, launcher, notifications, OSD, lock, idle, night light,
  # clipboard history, polkit prompts. Started by niri; config in ../noctalia.
  programs.noctalia.enable = true;

  # Laptop power, as on Mint: power profiles and battery info.
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # GitHub's host key, so the first git clone over SSH asks nothing.
  programs.ssh.knownHosts."github.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

  # CUPS, with avahi so network printers appear in the add-printer dialog.
  services.printing.enable = true;
  services.avahi = { enable = true; nssmdns4 = true; };

  # Weekly cleanup. Updates are manual: Super+Shift+S or Settings > Updates.
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 14d"; };
  nix.optimise.automatic = true;

  environment.variables.EDITOR = "hx";

  environment.systemPackages = with pkgs; [
    git
    helix
    nautilus
    # programs the niri binds call
    wezterm playerctl
    # volume mixer for Settings > Sound
    pavucontrol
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
