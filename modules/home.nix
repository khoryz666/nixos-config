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
  welcome = command "welcome" (common ++ (with pkgs; [
    networkmanager gh git openssh wezterm xdg-utils fprintd opencode claude-code
  ]) ++ [ save checkout backup-setup ]);
  settings = command "settings" (common ++ (with pkgs; [
    wezterm helix networkmanager wireplumber power-profiles-daemon fprintd system-config-printer xdg-utils
  ]) ++ [ save welcome backup-setup ]);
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
    "wezterm/wezterm.lua"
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
  # keybind-cheatsheet is no longer used (desk has its own), but it stays in the
  # list below: taking it out changes the hash. Drop it at the next bump.
  xdg.dataFile = lib.mapAttrs' (name: src: lib.nameValuePair "noctalia-plugins/${name}" {
    source = pkgs.fetchFromGitHub (src // {
      owner = "noctalia-dev";
      postFetch = "rm -f $out/catalog.toml";
    });
  }) {
    official = {
      repo = "official-plugins";
      rev = "4d299c298adda811d188f34f139eb0aa722a4614";
      sparseCheckout = [ "wallhaven" ];
      hash = "sha256-sXh6m46ceAkX1TJ/nAkQ7bsS4IgvgGXIej6hO/FOYSI=";
    };
    community = {
      repo = "community-plugins";
      rev = "a8d4cf374391b3fdab5ab52847b5e5c803447acf";
      sparseCheckout = [ "keybind-cheatsheet" "niri-displays" "usb-manager" ];
      hash = "sha256-JwUXraG86Lz3xAvspvTD4j2thHBzc3DxDCKfYY1s2QU=";
    };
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

  # Login: attach the checkout to GitHub history. Nothing is pushed or
  # installed without Win+S.
  systemd.user.services.nixos-config-checkout = {
    Unit = { Description = "Attach ~/nixos-config to GitHub"; After = [ "network-online.target" ]; };
    Service = { Type = "oneshot"; RemainAfterExit = true; ExecStart = "${checkout}/bin/checkout"; };
    Install.WantedBy = [ "default.target" ];
  };

  home.packages = [ pkgs.opencode save apply bt restore add-program welcome settings backup-setup ];

  xdg.desktopEntries.settings = {
    name = "Settings";
    comment = "Wi-Fi, Bluetooth, sound, displays, updates and more";
    exec = "settings";
    icon = "preferences-system";
  };
  xdg.desktopEntries.welcome = {
    name = "Setup";
    comment = "Password, Wi-Fi, GitHub, keys and sign-ins";
    exec = "welcome --all";
    icon = "preferences-system";
  };

  # Folders open in Luciole; VSCodium also claims them. Pictures and PDFs open
  # in Chrome, which views them fine, instead of draw.io or LibreOffice. Video,
  # music and archives open in Celluloid and File Roller, which claim them.
  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "inode/directory" = "dev.noctalia.luciole.desktop";
    } // lib.genAttrs [
      "application/pdf"
      "image/png" "image/jpeg" "image/gif" "image/webp" "image/avif" "image/bmp" "image/svg+xml"
    ] (_: "google-chrome.desktop");
  };

  # Wallpapers: a fixed set of calm 4K pictures from wallhaven, fetched at build
  # time (not kept in the repo). Noctalia shows a random one at every start and
  # themes the desktop from it, see ../noctalia/config.toml.
  home.file = lib.mapAttrs' (name: hash: lib.nameValuePair "Pictures/Wallpapers/${name}" {
    source = pkgs.fetchurl {
      url = "https://w.wallhaven.cc/full/${builtins.substring 0 2 name}/wallhaven-${name}";
      inherit hash;
    };
  }) {
    "21ooly.jpg" = "sha256-b97T/emptGrx4FIerSsblVjS+1WqV4zZ2+W22gNRSik="; # layered hills in warm haze
    "7jx17y.jpg" = "sha256-BkP7n/xIKzCIF2ONJC+AP+iWfd+BBhyw2R2vzgnNa9o="; # pier in pastel fog
    "7jx5l3.jpg" = "sha256-D6aGHH3keYkHtYuU+/Z9RVPCrD0qZYpyWk9WJtfDrxM="; # red hut on a misty moor
    "5yp859.png" = "sha256-rybwG+6oygQLSvpaltmut0epwBVjhXZrDX2fOMiu0Xs="; # golden sea at sunrise
    "vpeek5.png" = "sha256-PRiTzSX+tIrqkCb5l3GYKClZcDq9C/ZSDAEIcUO4NMw="; # torii gate in white mist
    "e83lkr.jpg" = "sha256-xIlQmNfG61W/HFesugfzKmM20UatDUFE9G5+m9UmHwA="; # violet lake, illustrated
    "lyw6jp.jpg" = "sha256-cZY0GaLmv/7E1XjeYhhuRGVTu2cmd8g1WQQEqzM7ylU="; # sage cliffs and sailboat, illustrated
    "xejzlz.jpg" = "sha256-/cm/hl7Ojy/cGtn6/cJZgVhG/B9s72IBZJ8rlczLsBg="; # pink dawn over a still lake
    "ly251q.jpg" = "sha256-jXhiJAPViZFD4qkYH7Oij6xpSlTPVA7ZA+jUgFHU6DA="; # green forest in mist
    "6le786.png" = "sha256-adsyPlveYkGlbodTzgcgB51cJ0UES39G4ChJRYgNRDs="; # moth under the moon, dark minimal
    "21jo2y.png" = "sha256-vUeeBdZ6KE7LpXggtdj+XqO32qUTGeXv4BBYegYvJQk="; # blue lake and pines at dusk
  };

  # ~/Downloads, ~/Documents and friends exist from the first login.
  xdg.userDirs = { enable = true; createDirectories = true; };

  # direnv + nix-direnv. The nushell hook lives in ../nushell/config.nu because
  # Home Manager does not manage nushell here.
  programs.direnv = { enable = true; nix-direnv.enable = true; };

  # VSCodium settings and keybindings are plain files in ../vscodium, linked
  # below so an edit in the app is a git change. Extensions go in
  # programs.vscodium.profiles.default.extensions as nixpkgs packages.
  programs.vscodium = {
    enable = true;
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
