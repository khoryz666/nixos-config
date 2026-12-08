# Software carried over from the Linux Mint machine, plus Flatpak and AppImage support.
{ pkgs, lib, ... }:
{
  environment.systemPackages = with pkgs; [
    # Helix language servers (see helix/languages.toml) and the Wayland clipboard
    python3Packages.python-lsp-server typescript-language-server nil wl-clipboard

    # dev tools
    rustup nodejs pipx ripgrep jre gh
    claude-code # Claude Code CLI (`claude`); opencode comes from home.nix
    (python3.withPackages (ps: [ ps.playwright ])) # opencode's playwright skills use python
    playwright-test # `playwright` CLI for node

    # containers
    docker-compose podman-compose

    # apps
    google-chrome chromium vscodium obsidian zotero telegram-desktop discord zoom-us
    drawio obs-studio libreoffice

    # media and documents
    ffmpeg ocrmypdf tesseract

    # infra
    opentofu

    # Flathub app store, opened from Settings > Software
    gnome-software
  ];

  # Playwright's own browser downloads do not run on NixOS; use the nixpkgs build.
  # Its version must match the playwright library (both come from this nixpkgs).
  environment.sessionVariables = {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
  };

  # Zotero bundles Firefox ESR 140, end-of-life since 2026-10-13. Zotero ships
  # that engine on every platform, so this is the same risk as on Mint.
  # Matched by name, not version, so weekly nixpkgs bumps keep evaluating.
  # shortcut: allows any ESR 140 build; drop it once nixpkgs moves Zotero on.
  nixpkgs.config.allowInsecurePredicate = p: lib.getName p == "firefox-esr-140-bin-unwrapped";

  programs.firefox.enable = true;
  programs.steam.enable = true;

  virtualisation.docker.enable = true;
  virtualisation.podman.enable = true; # no dockerCompat: docker itself is installed
  virtualisation.libvirtd = {
    enable = true;
    qemu.swtpm.enable = true;
    qemu.vhostUserPackages = [ pkgs.virtiofsd ]; # virtiofs shared folders
  };
  programs.virt-manager.enable = true;
  users.users.hongye.extraGroups = [ "docker" "libvirtd" "kvm" ];

  # Same as Mint's zram-tools: zstd, half of RAM, priority 100.
  zramSwap = { enable = true; algorithm = "zstd"; memoryPercent = 50; priority = 100; };

  services.flatpak.enable = true;
  # Flatpak starts with no remotes; add Flathub once the network is up.
  systemd.services.flatpak-flathub = {
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    serviceConfig.Type = "oneshot";
    script = "flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo";
  };

  # Flatpak apps recorded by config-sync in ../state/flatpaks.txt (whatever was
  # installed from Software) are installed on every machine. Removing one there
  # does not uninstall it elsewhere.
  systemd.services.flatpak-install = {
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flatpak-flathub.service" ];
    path = [ pkgs.flatpak ];
    serviceConfig.Type = "oneshot";
    script = ''
      apps=$(grep -v '^$' ${../state/flatpaks.txt} || true)
      [ -z "$apps" ] || flatpak install --noninteractive --assumeyes flathub $apps
    '';
  };

  # Daily Flatpak app updates, the Flatpak half of automatic updates (the Nix
  # half is system.autoUpgrade in flake.nix).
  systemd.services.flatpak-update = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flatpak-flathub.service" ];
    path = [ pkgs.flatpak ];
    serviceConfig.Type = "oneshot";
    script = "flatpak update --noninteractive --assumeyes";
    startAt = "daily";
  };
  systemd.timers.flatpak-update.timerConfig = { Persistent = true; RandomizedDelaySec = "1h"; };

  # Printer setup backend for the Settings panel (bin/settings.sh).
  services.system-config-printer.enable = true;

  # Run AppImages directly (./App.AppImage), via binfmt and appimage-run.
  programs.appimage = { enable = true; binfmt = true; };
}
