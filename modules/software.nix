# Programs, containers, backups, printing and AppImage support.
{ config, pkgs, lib, username, zotero-flathub, ... }:
let
  # Notes when a backup finished, in /var/lib/<name>/last.
  stamp = name: pkgs.writeShellScript "${name}-stamp" "${pkgs.coreutils}/bin/date '+%Y-%m-%d %H:%M' > /var/lib/${name}/last";
  phone = "/etc/profiles/per-user/${username}/bin/phone"; # bin/phone.sh, from home.nix
  pptxgenjs = pkgs.callPackage ../pkgs/pptxgenjs.nix { };

  # Restic job <name>, to a USB drive with one ext4 partition labelled <label>:
  # its mount, the job, and a service that starts when the drive is plugged in.
  # INTENT: the laptop and the phone backups differ only in what they copy and as
  # whom; that is `backup` (restic options) and `service` (systemd options).
  usbBackup = { name, label, passwordName ? "password", backup, service ? { } }: {
    # The backup service mounts it. Not x-systemd.automount: Noctalia keeps asking
    # for the free space of a drive it has seen, so systemd was always waiting for
    # the drive, and then plugging it in does not start the backup.
    fileSystems."/mnt/${label}" = {
      device = "/dev/disk/by-label/${label}";
      fsType = "ext4";
      options = [ "noauto" "x-systemd.device-timeout=10" ];
    };
    services.restic.backups.${name} = {
      initialize = true;
      repository = "/mnt/${label}/restic";
      progressFps = 0.5; # for the bar in bin/backup-setup.sh
      passwordFile = "/etc/restic/${passwordName}"; # set by Settings, never in this repo
      pruneOpts = [ "--keep-daily 7" "--keep-weekly 4" "--keep-monthly 6" ];
    } // backup;
    # Start a backup as soon as the drive is plugged in. A daily timer that fires
    # while the drive is absent counts as a run, so it would never catch up.
    # Both conditions also make the service skip quietly until the password is set.
    systemd.services."restic-backups-${name}" = {
      wantedBy = [ "dev-disk-by\\x2dlabel-${label}.device" ];
      unitConfig.RequiresMountsFor = "/mnt/${label}";
      unitConfig.OnSuccess = "eject@${label}.service";
      unitConfig.OnFailure = "eject@${label}.service";
      unitConfig.ConditionPathExists = [
        "/dev/disk/by-label/${label}"
        "/etc/restic/${passwordName}"
      ];
      # When the last one finished, for Settings > Backups. The drive is usually
      # unplugged, so it cannot be asked.
      serviceConfig = {
        StateDirectory = "backup-${name}";
        ExecStartPost = "${stamp "backup-${name}"}";
      };
    } // service;
  };
in
{
  environment.systemPackages = with pkgs; [
    # Helix language servers (see helix/languages.toml) and the Wayland clipboard
    python3Packages.python-lsp-server typescript-language-server nil wl-clipboard
    # more servers Helix finds on its own: bash, JSON/CSS/HTML, YAML, TOML, Markdown
    bash-language-server vscode-langservers-extracted yaml-language-server taplo marksman

    # dev tools
    nodejs ripgrep jre gh
    antigravity-cli # `agy`, Antigravity's terminal agent
    jq fd file tree unzip zip wget htop fastfetch
    gcc gnumake # native npm and pip builds outside a dev shell
    # opencode's playwright and document skills use python
    (python3.withPackages (ps: with ps; [
      playwright pypdf pdfplumber reportlab pdf2image
      openpyxl pandas python-pptx pillow defusedxml lxml pytesseract
    ]))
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
    ffmpeg ocrmypdf tesseract poppler-utils qpdf markitdown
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
    NODE_PATH = "${pptxgenjs}/lib/node_modules"; # opencode's pptx skill uses pptxgenjs
  };

  # Zotero ready made from zotero.org, so no laptop compiles it. pkgs/zotero.nix
  # says why.
  nixpkgs.overlays = [ (final: _: { zotero = final.callPackage ../pkgs/zotero.nix { inherit zotero-flathub; }; }) ];
  # Zotero adds its LibreOffice plugin by itself, but only looks in /usr/bin and
  # /opt, and shows an error if it cannot list /opt. Docker creates that 0711.
  systemd.tmpfiles.rules = [
    "L+ /usr/bin/unopkg - - - - ${pkgs.libreoffice}/bin/unopkg"
    "d /opt 0755 root root -"
  ];

  # Both browsers: DuckDuckGo, an ad blocker, and Vimium for every link by
  # keyboard (`?` on a page lists its keys). No telemetry, promotions or saved
  # passwords. They already follow the day and night theme.
  programs.firefox = {
    enable = true;
    policies = {
      ExtensionSettings = lib.mapAttrs (_: slug: {
        installation_mode = "force_installed";
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
      }) {
        "{d7742d87-e61d-4b78-b8a1-b469842139fa}" = "vimium-ff";
        "uBlock0@raymondhill.net" = "ublock-origin";
      };
      SearchEngines.Default = "DuckDuckGo";
      EnableTrackingProtection.Category = "strict"; # a broken site: the shield in the address bar
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      OfferToSaveLogins = false;
      DisplayBookmarksToolbar = "newtab";
      FirefoxHome = {
        Search = true; TopSites = true;
        SponsoredTopSites = false; Highlights = false; Stories = false; SponsoredStories = false;
      };
      FirefoxSuggest = { SponsoredSuggestions = false; ImproveSuggest = false; };
      UserMessaging = { ExtensionRecommendations = false; FeatureRecommendations = false; SkipOnboarding = true; };
    };
  };
  # Policies only, no Chromium: Google Chrome reads them too.
  programs.chromium = {
    enable = true;
    extensions = [
      "dbepggeogbaibhgnhhndojpepiihcmeb" # Vimium
      "ddkjiahejlhfcafbddmgiahcphecmpfh" # uBlock Origin Lite, Chrome no longer runs the full one
    ];
    defaultSearchProviderEnabled = true;
    defaultSearchProviderSearchURL = "https://duckduckgo.com/?q={searchTerms}";
    defaultSearchProviderSuggestURL = "https://duckduckgo.com/ac/?q={searchTerms}&type=list";
    extraOpts = {
      DefaultSearchProviderName = "DuckDuckGo";
      DefaultSearchProviderKeyword = "duckduckgo.com";
      BrowserSignin = 0; # else signing in to Gmail signs in Chrome too. Firefox never does this
      PasswordManagerEnabled = false;
      MetricsReportingEnabled = false;
      UrlKeyedAnonymizedDataCollectionEnabled = false; # sends visited addresses to Google
      PromotionsEnabled = false;
      DefaultBrowserSettingEnabled = false; # Firefox is, see home.nix
      NTPCardsVisible = false;
    };
    # Only defaults, so Chrome's settings can still turn them off for a site that breaks.
    extraOptsRecommended = {
      BlockThirdPartyCookies = true;
      HttpsOnlyMode = "force_balanced_enabled";
    };
  };
  programs.steam.enable = true;

  # The phone over Wi-Fi: its notices and battery here, files and copied text both
  # ways. Used through ../bin/phone.sh. Opens ports 1714 to 1764, where anyone on the
  # same Wi-Fi can ask to pair, and nothing more until you accept.
  programs.kdeconnect.enable = true;

  # Rootless Podman and rootful Docker side by side: `podman` and `docker` are
  # separate engines with separate images. Docker is rootful for the widest
  # compatibility (/var/run/docker.sock, low ports, --privileged); the docker
  # group is root-equivalent, accepted for that.
  # dns_enabled: compose services reach each other by name.
  virtualisation.podman = { enable = true; defaultNetwork.settings.dns_enabled = true; };
  virtualisation.docker.enable = true;
  # Docker starts at its first use. At boot it waits for Wi-Fi, and the login
  # screen waits for it. The cost: `--restart always` containers wait for that too.
  virtualisation.docker.enableOnBoot = false;
  users.users.${username}.extraGroups = [ "docker" "kvm" "scanner" "lp" ]; # Docker; quickemu VMs; scanners (hardware.sane below)

  # Same as Mint's zram-tools: zstd, half of RAM, priority 100.
  zramSwap = { enable = true; algorithm = "zstd"; memoryPercent = 50; priority = 100; };

  imports = [
    # Backups on a USB drive kept somewhere other than the laptop bag. Restore
    # works from the drive alone, unlike the snapshots on the same disk.
    (usbBackup {
      name = "usb";
      label = "backup";
      backup = {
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
          "/home/${username}/Downloads"
          "/home/${username}/VMs/*/*.iso" # installers, which can be downloaded again
        ];
        timerConfig = { OnCalendar = "daily"; Persistent = true; RandomizedDelaySec = "1h"; };
      };
    })
    # The same for an Android phone, on a drive of its own labelled "phone". Only
    # the user can read a phone (it is mounted in their session), so this runs as
    # the user. No timer: the phone must be unlocked by hand, see bin/phone.sh.
    (usbBackup {
      name = "phone";
      label = "phone";
      passwordName = "phone-password";
      backup = {
        user = username;
        dynamicFilesFrom = "${phone} path";
        backupCleanupCommand = "${phone} told || true";
        exclude = [
          "/run/user/*/gvfs/*/*/Android/data" # Android does not let anyone read these two
          "/run/user/*/gvfs/*/*/Android/obb"
          ".thumbnails"
          ".trashed-*"
        ];
        extraBackupArgs = [ "--ignore-ctime" "--ignore-inode" ]; # both change each time a phone is plugged in
        timerConfig = null;
      };
      service.environment.GIO_EXTRA_MODULES = "${config.services.gvfs.package}/lib/gio/modules"; # lets gio see phones
    })
  ];

  # Unmounts a backup drive, so it can be unplugged. Not from the backup itself:
  # stopping the mount cancels a backup that is still ending, and it reads as failed.
  systemd.services."eject@".serviceConfig = {
    Type = "oneshot";
    ExecStart = "${config.systemd.package}/bin/systemctl stop mnt-%i.mount";
  };

  # Printer setup backend for the Settings panel (bin/settings.sh).
  services.system-config-printer.enable = true;
  # Scanning: USB scanners, and network printer-scanners found through avahi
  # (sane-airscan). Document Scanner is in the app launcher.
  hardware.sane = { enable = true; extraBackends = [ pkgs.sane-airscan ]; };

  # Run AppImages directly (./App.AppImage), via binfmt and appimage-run.
  programs.appimage = { enable = true; binfmt = true; };
}
