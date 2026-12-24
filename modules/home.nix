# Home Manager for the user. Links the app config files to the checkout in
# ~/nixos-config, not to the read-only Nix store, so every edit (by hand or by
# the app) is a git change. Win+S saves, sends and applies it.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ config, pkgs, lib, sourceRev, host, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";
  link = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
  # A command from ../bin with the tools it needs pinned, so it works on a fresh
  # install. INTENT: these commands hold all the logic of the desktop panels in
  # ../noctalia/plugins/desk, and each also runs by hand in a terminal. The
  # user's own PATH stays behind the pinned tools: sudo and pkexec must come from
  # /run/wrappers, and noctalia, niri and nix from the running system.
  command = name: runtimeInputs: pkgs.writeShellApplication {
    inherit name runtimeInputs;
    text = builtins.readFile ../bin/${name}.sh;
  };
  common = with pkgs; [ coreutils gnugrep gnused gawk findutils jq util-linux ];

  # Login: attach the checkout made below to GitHub history.
  checkout = command "checkout" (with pkgs; [ git openssh coreutils libnotify ]);
  # The root half of a save. Not in home.packages: only `save` calls it.
  system-switch = command "system-switch" (with pkgs; [ coreutils nix systemd ]);
  save = command "save" (common ++ (with pkgs; [ git openssh less ]) ++ [ checkout system-switch ]);
  apply = command "apply" [ pkgs.git save ]; # Win+Shift+S
  backup-setup = command "backup-setup" (with pkgs; [ coreutils util-linux ]);
  bt = command "bt" (common ++ [ pkgs.bluez ]);
  restore = command "restore" common;
  add-program = command "add-program" common;
  open-note = command "open-note" (with pkgs; [ coreutils jq procps obsidian ]);
  setup = command "setup" (common ++ (with pkgs; [
    gum networkmanager gh git openssh ghostty xdg-utils fprintd opencode claude-code sqlite
  ]) ++ [ save checkout backup-setup ]);
  factory-reset = command "factory-reset" (common ++ [ pkgs.gum pkgs.ghostty save ]);
  settings = command "settings" (common ++ (with pkgs; [
    ghostty helix networkmanager wireplumber power-profiles-daemon fprintd system-config-printer xdg-utils
  ]) ++ [ save setup factory-reset backup-setup ]);
in
{
  xdg.configFile = lib.genAttrs [
    "git/config"
    "helix/config.toml"
    "helix/languages.toml"
    "nushell/config.nu"
    "niri/config.kdl"
    "opencode/opencode.json"
    "opencode/cli.json"
    "opencode/skills"
    "opencode/learned/preferences.md"
    "ghostty/config"
    "noctalia/config.toml"
    "luciole/config.toml"
  ] (path: { source = link path; }) // {
    # Display settings for this machine, included by ../niri/config.kdl.
    "niri/outputs.kdl".source = link "hosts/${host}/niri-output.kdl";
    # VSCodium writes through these links, so edits are git changes.
    "VSCodium/User/settings.json".source = link "vscodium/settings.json";
    "VSCodium/User/keybindings.json".source = link "vscodium/keybindings.json";
  };

  # Noctalia plugins, pinned here rather than cloned by Noctalia at first login:
  # its clone of the 120 MB community repo fails on a slow connection and never
  # retries. Only the plugins enabled in ../noctalia/config.toml are fetched; to
  # add one, list its folder here and its id there. To update, bump rev and hash.
  # catalog.toml goes, so Noctalia lists the folders present, not the whole repo.
  xdg.dataFile = lib.mapAttrs' (name: src: lib.nameValuePair "noctalia-plugins/${name}" {
    source = pkgs.fetchFromGitHub (src // {
      owner = "noctalia-dev";
      postFetch = "rm -f $out/catalog.toml";
    });
  }) {
    community = {
      repo = "community-plugins";
      rev = "a8d4cf374391b3fdab5ab52847b5e5c803447acf";
      sparseCheckout = [ "niri-displays" "usb-manager" ];
      hash = "sha256-uJfh9xNkG1XSytybB7rVtrqePYXlxrpDY36lW/D5L44=";
    };
  } // {
    # The one wallpaper, drawn in ../noctalia/wallpaper.svg and rendered here at
    # 4K (16:10, as ThinkPads are). Noctalia shows it and themes the desktop from it.
    "wallpaper.png".source = pkgs.runCommand "wallpaper.png" { nativeBuildInputs = [ pkgs.resvg ]; } ''
      resvg --width 3840 --height 2400 ${../noctalia/wallpaper.svg} $out
    '';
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

  # Noctalia encrypts clipboard and notification history. Its key is this file,
  # because there is no keyring to hold it (see ./system.nix). Made once and kept:
  # a new key cannot open old history, so history from an older key goes with it.
  home.activation.noctaliaKey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    key="${config.xdg.stateHome}/nixos-config/noctalia-key"
    if [ ! -s "$key" ]; then
      run mkdir -p "''${key%/*}"
      run rm -rf "${config.xdg.stateHome}/noctalia/clipboard" "${config.xdg.stateHome}/noctalia/notification_history.enc"
      if [ -z "''${DRY_RUN:-}" ]; then
        (umask 077; ${pkgs.coreutils}/bin/od -An -vtx1 -N32 /dev/urandom | ${pkgs.coreutils}/bin/tr -d ' \n' > "$key")
      fi
    fi
  '';

  # Login: attach the checkout to GitHub history. Nothing is pushed or
  # installed without Win+S.
  systemd.user.services.nixos-config-checkout = {
    Unit = { Description = "Attach ~/nixos-config to GitHub"; After = [ "network-online.target" ]; };
    Service = { Type = "oneshot"; RemainAfterExit = true; ExecStart = "${checkout}/bin/checkout"; };
    Install.WantedBy = [ "default.target" ];
  };

  home.packages = [ pkgs.opencode save apply bt restore add-program setup settings factory-reset backup-setup ];

  xdg.desktopEntries.settings = {
    name = "Settings";
    comment = "Wi-Fi, Bluetooth, sound, displays, updates and more";
    exec = "settings";
    icon = "preferences-system";
  };
  xdg.desktopEntries.setup = {
    name = "Setup";
    comment = "Password, Wi-Fi, GitHub, keys and sign-ins";
    exec = "setup open";
    icon = "preferences-system";
  };
  # WhatsApp has no Linux app: the official web version in its own Chrome window.
  xdg.desktopEntries.whatsapp = {
    name = "WhatsApp";
    exec = "google-chrome-stable --app=https://web.whatsapp.com";
    icon = "google-chrome";
  };
  # Obsidian's own entry does not claim Markdown files.
  xdg.desktopEntries.open-note = {
    name = "Obsidian";
    exec = "${open-note}/bin/open-note %f";
    icon = "obsidian";
    mimeType = [ "text/markdown" ];
    noDisplay = true; # only for opening files; the launcher has Obsidian already
  };

  # Firefox is the default browser. Folders open in Luciole; VSCodium also
  # claims them. Pictures and PDFs open in Firefox, which views them fine,
  # instead of draw.io or LibreOffice. Video, music and archives open in
  # Celluloid and File Roller, which claim them.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = "dev.noctalia.luciole.desktop";
      "inode/mount-point" = "dev.noctalia.luciole.desktop"; # the top folder of a USB drive; without it xdg-open falls back to Firefox
      "text/markdown" = "open-note.desktop";
    } // lib.genAttrs [
      "x-scheme-handler/http" "x-scheme-handler/https" "x-scheme-handler/about" "x-scheme-handler/unknown"
      "text/html" "application/xhtml+xml"
      "application/pdf"
      "image/png" "image/jpeg" "image/gif" "image/webp" "image/avif" "image/bmp" "image/svg+xml"
    ] (_: "firefox.desktop");
  };


  # ~/Downloads, ~/Documents and friends exist from the first login. There is
  # no ~/Desktop: apps that save to the desktop save to ~/Documents instead.
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    desktop = "${config.home.homeDirectory}/Documents";
  };

  # direnv + nix-direnv. The nushell hook lives in ../nushell/config.nu because
  # Home Manager does not manage nushell here.
  programs.direnv = { enable = true; nix-direnv.enable = true; };

  # `tldr tar`: short examples for a command. Fetches its pages on first use.
  programs.tealdeer = { enable = true; enableAutoUpdates = false; settings.updates.auto_update = true; };

  # VSCodium settings and keybindings are plain files in ../vscodium, linked
  # below so an edit in the app is a git change. Extensions go in
  # programs.vscodium.profiles.default.extensions as nixpkgs packages.
  programs.vscodium = {
    enable = true;
    argvSettings.password-store = "basic"; # no keyring, see ./system.nix
    profiles.default = {
      userSettings = { }; # empty: the linked files below are the source
      keybindings = [ ];
      extensions = [ pkgs.vscode-extensions.mkhl.direnv ]; # loads each project's .envrc
    };
  };

  # Dark GTK 3 theme and libadwaita dark mode. Colours come from the wallpaper:
  # Noctalia writes noctalia.css next to these files at every wallpaper change.
  gtk = {
    enable = true;
    theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
    gtk3.extraCss = ''@import url("noctalia.css");'';
    gtk4.extraCss = ''@import url("noctalia.css");'';
  };
  dconf.settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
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
