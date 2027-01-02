# Home Manager for the user. Links the app config files to the checkout in
# ~/nixos-config, not to the read-only Nix store, so every edit (by hand or by
# the app) is a git change. Win+S saves, sends and applies it.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ config, pkgs, lib, sourceRev, github, noctalia-plugins, ... }:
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
  save = command "save" (common ++ (with pkgs; [ git openssh less gitleaks libnotify ]) ++ [ checkout system-switch ]);
  apply = command "apply" [ pkgs.git save ]; # Win+Shift+S
  backup-setup = command "backup-setup" (with pkgs; [ coreutils util-linux restic gum jq libnotify networkmanager ]);
  bt = command "bt" (common ++ [ pkgs.bluez ]);
  restore = command "restore" common;
  phone = command "phone" (common ++ (with pkgs; [ git glib gum libnotify rsync systemd udisks2 ]));
  add-program = command "add-program" common;
  day-night = command "day-night" (with pkgs; [ coreutils gnugrep gnused resvg systemd util-linux ]);
  screensaver = command "screensaver" (with pkgs; [ coreutils jq util-linux ]);
  open-note = command "open-note" (with pkgs; [ coreutils jq procps obsidian ]);
  setup = command "setup" (common ++ (with pkgs; [
    gum networkmanager gh git openssh ghostty xdg-utils fprintd opencode sqlite
  ]) ++ [ save checkout restore backup-setup ]);
  factory-reset = command "factory-reset" (common ++ [ pkgs.gum pkgs.ghostty save ]);
  settings = command "settings" (common ++ (with pkgs; [
    git ghostty helix networkmanager wireplumber power-profiles-daemon fprintd system-config-printer xdg-utils
  ]) ++ [ save setup factory-reset backup-setup phone day-night ]);
in
{
  imports = [ ./agents.nix ];
  _module.args = { inherit repo link; }; # for ./agents.nix

  xdg.configFile = lib.genAttrs [
    "git/config"
    "helix/config.toml"
    "helix/languages.toml"
    "nushell/config.nu"
    "niri/config.kdl"
    "ghostty/config"
    "ghostty/screensaver.glsl"
    "noctalia/config.toml"
    "noctalia/palettes/Hongye.json"
    "luciole/config.toml"
    "zed/settings.json"
    "zed/keymap.json"
  ] (path: { source = link path; });

  xdg.dataFile = {
    # Noctalia plugins from others. Only the ones enabled in ../noctalia/config.toml
    # are listed; to add one, put its folder here and its id there. Not cloned by
    # Noctalia itself: that fails on a slow connection and never retries.
    "noctalia-plugins/community".source = pkgs.runCommand "noctalia-plugins" { } ''
      mkdir $out
      cp -r --no-preserve=mode ${noctalia-plugins}/{niri-displays,usb-manager} $out
      patch -d $out -p1 < ${../pkgs/usb-manager.patch}
    '';
  } // lib.mapAttrs' (mode: { url, hash, args }: lib.nameValuePair "wallpaper-${mode}.jpg" {
    # Curated real-world day and night wallpapers from Wikimedia Commons,
    # cropped and toned to 4K 16:9 at build time (no generated graphics, no
    # large binaries in git). ../bin/day-night.sh picks one.
    source = pkgs.runCommand "wallpaper-${mode}.jpg" {
      nativeBuildInputs = [ pkgs.imagemagick ];
    } ''
      magick -define jpeg:size=7680x4320 ${pkgs.fetchurl { inherit url hash; }} \
        ${args} -quality 90 $out
    '';
  }) {
    # Day: Hasegawa Tohaku, Pine Trees (Shorin-zu byobu, c. 1595, Public Domain, Tokyo National Museum).
    light = {
      url = "https://upload.wikimedia.org/wikipedia/commons/2/23/Hasegawa_Tohaku_-_Pine_Trees_%28Sh%C5%8Drin-zu_by%C5%8Dbu%29_-_right_hand_screen.jpg";
      hash = "sha256-sXiilWV/eQqt78VrspL+7cGpXkfv/gjHPVbXvSzXqjM=";
      args = "-shave 3%x5% -resize 3840x2160^ -gravity center -extent 3840x2160 -modulate 106,68,100";
    };
    # Night: Beinecke Rare Book & Manuscript Library, Yale University (CC BY-SA 4.0).
    dark = {
      url = "https://upload.wikimedia.org/wikipedia/commons/7/79/Beinecke_Rare_Book_%26_Manuscript_Library_Interior.jpg";
      hash = "sha256-YOm+KQvpfv3qXd3n5LINutb15wzQCaAB06Y8UKyKmVQ=";
      args = "-resize 3840x2160^ -gravity center -extent 3840x2160 -modulate 62,72,100";
    };
  };

  # Settings changed in Noctalia's window go to ~/.local/state. Linking the file
  # makes Noctalia write through it, so every change is a git change.
  xdg.stateFile."noctalia/settings.toml".source = link "noctalia/settings.toml";

  # The VM's settings only. Its disk and ISOs stay in ~/VMs/windows-11: too big for git.
  home.file."VMs/windows-11.conf".source = link "quickemu/windows-11.conf";
  # A disposable browser behind a VPN. ~/VMs/browser holds its disk and VPN key, never in git.
  home.file."VMs/browser.conf".source = link "quickemu/browser.conf";

  # The links above need the checkout, so a new machine gets one straight away:
  # a copy of the repo this system was built from, without network. The login
  # service attaches it to the GitHub history once online (see .git/adopt).
  home.activation.nixosConfigCheckout = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
    if [ ! -e "${repo}" ]; then
      run cp -r --preserve=mode ${../.} "${repo}"
      run chmod -R u+w "${repo}"
      run rm -rf "${repo}/.git" # some flake sources carry one; start clean
      run ${pkgs.git}/bin/git -C "${repo}" init -q -b main
      run ${pkgs.git}/bin/git -C "${repo}" remote add origin https://github.com/${github}.git
      run ${pkgs.git}/bin/git -C "${repo}" config remote.origin.pushurl git@github.com:${github}.git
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

  # LibreOffice with ribbon tabs, as in WPS Office. It rewrites its settings file
  # itself, so this only adds what is missing: View > User Interface still wins.
  # Close LibreOffice before a save, or it writes its old settings back on exit.
  home.activation.libreofficeTabs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -z "''${DRY_RUN:-}" ]; then
      xcu="${config.xdg.configHome}/libreoffice/4/user/registrymodifications.xcu"
      if [ ! -s "$xcu" ]; then
        mkdir -p "''${xcu%/*}"
        printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<oor:items xmlns:oor="http://openoffice.org/2001/registry">' '</oor:items>' > "$xcu"
      fi
      modes=/org.openoffice.Office.UI.ToolbarMode
      for app in Writer Calc Impress Draw; do
        grep -qF "oor:name=\"Active$app\"" "$xcu" \
          || sed -i "s|</oor:items>|<item oor:path=\"$modes\"><prop oor:name=\"Active$app\" oor:op=\"fuse\"><value>notebookbar.ui</value></prop></item>\n&|" "$xcu"
        grep -qF "Application['$app']" "$xcu" \
          || sed -i "s|</oor:items>|<item oor:path=\"$modes/Applications/org.openoffice.Office.UI.ToolbarMode:Application['$app']\"><prop oor:name=\"Active\" oor:op=\"fuse\"><value>notebookbar.ui</value></prop></item>\n&|" "$xcu"
      done
    fi
  '';

  # Login: attach the checkout to GitHub history. Nothing is pushed or
  # installed without Win+S.
  systemd.user.services.nixos-config-checkout = {
    Unit = { Description = "Attach ~/nixos-config to GitHub"; After = [ "network-online.target" ]; };
    Service = { Type = "oneshot"; RemainAfterExit = true; ExecStart = "${checkout}/bin/checkout"; };
    Install.WantedBy = [ "default.target" ];
  };

  # The weekly update. Root is still asked for at the end, with a touch or the
  # password: without that, any program could install a system of its own.
  systemd.user.services.nixos-config-update = {
    Unit = {
      Description = "Update this laptop when the last update is a week old";
      ConditionACPower = true;
      X-SwitchMethod = "keep-old"; # it is running when it switches, and must not be stopped by that
    };
    Service = { Type = "oneshot"; ExecStart = "${save}/bin/save auto"; };
  };
  systemd.user.timers.nixos-config-update = {
    Unit.Description = "Look every hour for a good moment to update";
    Timer.OnCalendar = "hourly";
    Install.WantedBy = [ "timers.target" ];
  };

  home.packages = [ pkgs.adw-gtk3 day-night screensaver save apply bt restore phone add-program setup settings factory-reset backup-setup ];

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
  # Noctalia's own entry starts the shell, which already runs, so nothing happens.
  xdg.desktopEntries."dev.noctalia.Noctalia" = {
    name = "Noctalia";
    comment = "Settings of the desktop shell";
    exec = "noctalia msg settings-open";
    icon = "noctalia";
  };
  # WhatsApp has no Linux app: the official web version in its own Chrome window.
  xdg.desktopEntries.whatsapp = {
    name = "WhatsApp";
    exec = "google-chrome-stable --app=https://web.whatsapp.com";
    icon = "google-chrome";
  };
  xdg.desktopEntries.windows-11 = {
    name = "Windows 11";
    exec = "quickemu --vm windows-11.conf";
    icon = "qemu";
    settings.Path = "${config.home.homeDirectory}/VMs"; # the .conf has relative paths
  };
  xdg.desktopEntries.browser-vm = {
    name = "Browser VM";
    exec = "quickemu --vm ${config.home.homeDirectory}/VMs/browser.conf";
    icon = "qemu";
  };
  # Obsidian's own entry does not claim Markdown files.
  xdg.desktopEntries.open-note = {
    name = "Obsidian";
    exec = "${open-note}/bin/open-note %f";
    icon = "obsidian";
    mimeType = [ "text/markdown" ];
    noDisplay = true; # only for opening files; the launcher has Obsidian already
  };

  # Firefox is the default browser. Folders open in Luciole.
  # Pictures and PDFs open in Firefox, which views them fine,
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
  # no ~/Desktop: $HOME is how XDG says "none". Pointing it at ~/Documents made
  # Luciole label that folder Desktop and drop Documents from the sidebar.
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    desktop = config.home.homeDirectory;
  };

  # direnv + nix-direnv. The nushell hook lives in ../nushell/config.nu because
  # Home Manager does not manage nushell here.
  programs.direnv = { enable = true; nix-direnv.enable = true; };

  # `tldr tar`: short examples for a command. Fetches its pages on first use.
  programs.tealdeer = { enable = true; enableAutoUpdates = false; settings.updates.auto_update = true; };

  # Colours come from palettes/Hongye.json: Noctalia writes noctalia.css next to
  # these files and sets the GTK theme and color-scheme, light by day and dark by
  # night. Do not set those here, or every save would undo it.
  gtk = {
    enable = true;
    gtk3.extraCss = ''@import url("noctalia.css");'';
    gtk4.extraCss = ''@import url("noctalia.css");'';
  };
  # Celluloid asks for dark at all times unless told not to.
  dconf.settings."io/github/celluloid-player/celluloid".dark-theme-enable = false;
  # Scrollbars that stay visible. GTK has this for all apps only, not per app.
  dconf.settings."org/gnome/desktop/interface".overlay-scrolling = false;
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
