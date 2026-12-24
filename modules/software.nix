# Software carried over from the Linux Mint machine, plus Flatpak, Syncthing and
# AppImage support.
{ pkgs, lib, username, ... }:
{
  environment.systemPackages = with pkgs; [
    # Helix language servers (see helix/languages.toml) and the Wayland clipboard
    python3Packages.python-lsp-server typescript-language-server nil wl-clipboard
    # more servers Helix finds on its own: bash, JSON/CSS/HTML, YAML, TOML, Markdown
    bash-language-server vscode-langservers-extracted yaml-language-server taplo marksman

    # dev tools
    nodejs ripgrep jre gh
    jq fd file tree unzip zip wget htop
    gcc gnumake # native npm and pip builds outside a dev shell
    claude-code # Claude Code CLI (`claude`); opencode comes from home.nix
    (python3.withPackages (ps: [ ps.playwright ])) # opencode's playwright skills use python
    playwright-test # `playwright` CLI for node

    # containers
    podman-compose docker-compose # `docker compose` for rootful Docker
    quickemu # VMs of any distro or Windows: `quickget windows 11`, then `quickemu --vm windows-11.conf`

    # apps
    (google-chrome.override { commandLineArgs = "--password-store=basic"; }) # no keyring, see system.nix
    obsidian zotero telegram-desktop discord zoom-us
    zed-editor # code editor; settings and extensions are in ../zed
    drawio obs-studio libreoffice simple-scan

    # what a browser cannot open: any video or music file, and archives
    celluloid file-roller
    ytcut # terminal music player that adds songs from YouTube; from flake.nix
    # media and documents
    ffmpeg ocrmypdf tesseract
    # Whole-disk snapshots, for when Settings > Restore a file is not enough
    btrfs-assistant

    # infra
    opentofu
    restic # restore from the USB backup drive

    # Open > add puts new programs above this line
  ];

  # Playwright's own browser downloads do not run on NixOS; use the nixpkgs build.
  # Its version must match the playwright library (both come from this nixpkgs).
  environment.sessionVariables = {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
  };

  # Zotero ready made from zotero.org, so no laptop compiles it. pkgs/zotero.nix
  # says why. It still carries Firefox ESR 140, end-of-life since 2026-10-13. That
  # engine is in Zotero 10 on every platform, so this is the same risk as on Mint.
  nixpkgs.overlays = [ (final: _: { zotero = final.callPackage ../pkgs/zotero.nix { }; }) ];

  programs.firefox.enable = true;
  programs.steam.enable = true;

  # Rootless Podman and rootful Docker side by side: `podman` and `docker` are
  # separate engines with separate images. Docker is rootful for the widest
  # compatibility (/var/run/docker.sock, low ports, --privileged); the docker
  # group is root-equivalent, accepted for that.
  # dns_enabled: compose services reach each other by name.
  virtualisation.podman = { enable = true; defaultNetwork.settings.dns_enabled = true; };
  virtualisation.docker.enable = true;
  users.users.${username}.extraGroups = [ "docker" "kvm" "scanner" "lp" ]; # Docker; quickemu VMs; scanners (hardware.sane below)

  # Same as Mint's zram-tools: zstd, half of RAM, priority 100.
  zramSwap = { enable = true; algorithm = "zstd"; memoryPercent = 50; priority = 100; };

  # Flatpak apps are declared in Nix and installed at rebuild. Add Flathub app
  # IDs to services.flatpak.packages. Updates run from Settings > Updates.
  services.flatpak = {
    enable = true;
    packages = [ ];
  };

  # Files a config repo cannot carry. Syncthing syncs ~/Documents with the
  # other machine, once the folder is shared with it: Setup > Documents.
  services.syncthing = {
    enable = true;
    user = username;
    dataDir = "/home/${username}/Documents";
    configDir = "/home/${username}/.config/syncthing";
    openDefaultPorts = true;
  };

  # Backups on a USB drive kept somewhere other than the laptop bag. Restore
  # works from the drive alone, unlike Syncthing or the snapshots on the same
  # disk. The drive needs one ext4 partition labelled "backup"; Settings sets the
  # restic password in /etc/restic, never in this repo.
  fileSystems."/mnt/backup" = {
    device = "/dev/disk/by-label/backup";
    fsType = "ext4";
    options = [ "nofail" "x-systemd.automount" "x-systemd.device-timeout=10" ];
  };
  services.restic.backups.usb = {
    initialize = true;
    repository = "/mnt/backup/restic";
    passwordFile = "/etc/restic/password";
    paths = [
      "/home/${username}"
      "/etc/NetworkManager/system-connections"
      "/etc/ssh"
      "/var/lib/bluetooth"
    ];
    exclude = [
      "/home/${username}/.cache"
      "/home/${username}/.local/share/Trash"
      "/home/${username}/.local/share/Steam"
      "/home/${username}/.local/share/containers"
      "/home/${username}/.local/share/flatpak"
      "/home/${username}/Downloads"
    ];
    pruneOpts = [ "--keep-daily 7" "--keep-weekly 4" "--keep-monthly 6" ];
    timerConfig = { OnCalendar = "daily"; Persistent = true; RandomizedDelaySec = "1h"; };
  };
  # Start a backup as soon as the drive is plugged in. A daily timer that fires
  # while the drive is absent counts as a run, so it would never catch up.
  # Both conditions also make the service skip quietly until the password is set.
  systemd.services.restic-backups-usb = {
    wantedBy = [ "dev-disk-by\\x2dlabel-backup.device" ];
    unitConfig.ConditionPathExists = [
      "/dev/disk/by-label/backup"
      "/etc/restic/password"
    ];
    # When the last one finished, for Settings > Backups. The drive is usually
    # unplugged, so it cannot be asked.
    serviceConfig = {
      StateDirectory = "backup-usb";
      ExecStartPost = "${pkgs.writeShellScript "backup-stamp" "${pkgs.coreutils}/bin/date '+%Y-%m-%d %H:%M' > /var/lib/backup-usb/last"}";
    };
  };

  # Printer setup backend for the Settings panel (bin/settings.sh).
  services.system-config-printer.enable = true;
  # Scanning: USB scanners, and network printer-scanners found through avahi
  # (sane-airscan). Document Scanner is in the app launcher.
  hardware.sane = { enable = true; extraBackends = [ pkgs.sane-airscan ]; };

  # Run AppImages directly (./App.AppImage), via binfmt and appimage-run.
  programs.appimage = { enable = true; binfmt = true; };
}
