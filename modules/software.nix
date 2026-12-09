# Software carried over from the Linux Mint machine, plus Flatpak, Syncthing and
# AppImage support.
{ pkgs, lib, username, ... }:
{
  environment.systemPackages = with pkgs; [
    # Helix language servers (see helix/languages.toml) and the Wayland clipboard
    python3Packages.python-lsp-server typescript-language-server nil wl-clipboard

    # dev tools
    nodejs ripgrep jre gh
    claude-code # Claude Code CLI (`claude`); opencode comes from home.nix
    (python3.withPackages (ps: [ ps.playwright ])) # opencode's playwright skills use python
    playwright-test # `playwright` CLI for node

    # containers
    podman-compose

    # apps
    google-chrome vscodium obsidian zotero telegram-desktop discord zoom-us
    drawio obs-studio libreoffice

    # media and documents
    ffmpeg ocrmypdf tesseract

    # infra
    opentofu
  ];

  # Playwright's own browser downloads do not run on NixOS; use the nixpkgs build.
  # Its version must match the playwright library (both come from this nixpkgs).
  environment.sessionVariables = {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
  };

  # Zotero bundles Firefox ESR 140, end-of-life since 2026-10-13. Zotero ships
  # that engine on every platform, so this is the same risk as on Mint.
  # Pin the exact version, so a nixpkgs bump forces a review instead of
  # silently allowing a newer insecure build.
  nixpkgs.config.allowInsecurePredicate = p:
    lib.getName p == "firefox-esr-140-bin-unwrapped" && p.version == "140.17.0esr";

  programs.firefox.enable = true;
  programs.steam.enable = true;

  # Rootless Podman, with a `docker` alias for commands that expect it.
  # Docker would need the root-equivalent docker group.
  virtualisation.podman = { enable = true; dockerCompat = true; };
  virtualisation.libvirtd = {
    enable = true;
    qemu.swtpm.enable = true;
    qemu.vhostUserPackages = [ pkgs.virtiofsd ]; # virtiofs shared folders
  };
  programs.virt-manager.enable = true;
  users.users.${username}.extraGroups = [ "libvirtd" "kvm" ];

  # Same as Mint's zram-tools: zstd, half of RAM, priority 100.
  zramSwap = { enable = true; algorithm = "zstd"; memoryPercent = 50; priority = 100; };

  # Flatpak apps are declared in Nix and installed at rebuild. Add Flathub app
  # IDs to services.flatpak.packages. Updates run from Settings > Updates.
  services.flatpak = {
    enable = true;
    packages = [ ];
  };

  # Files a config repo cannot carry. Syncthing syncs ~/Documents with the
  # other machine; pair devices at http://127.0.0.1:8384 after login.
  services.syncthing = {
    enable = true;
    user = username;
    dataDir = "/home/${username}/Documents";
    configDir = "/home/${username}/.config/syncthing";
    openDefaultPorts = true;
  };

  # Printer setup backend for the Settings panel (bin/settings.sh).
  services.system-config-printer.enable = true;

  # Run AppImages directly (./App.AppImage), via binfmt and appimage-run.
  programs.appimage = { enable = true; binfmt = true; };
}
