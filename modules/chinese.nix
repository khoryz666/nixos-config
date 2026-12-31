# Chinese input and fonts. Input is Rime with the Wanxiang (万象拼音) schema and
# its grammar model, which ranks whole sentences instead of single words.
# Fonts match the Linux Mint setup: Noto CJK fallback plus AR PL and WenQuanYi.
{ pkgs, username, ... }:
let
  # Wanxiang's sentence model (~400 MB). Upstream re-uploads it under the same
  # "LTS" URL, so a hash-pinned fetch breaks fresh installs. Instead each login
  # downloads it if it is missing or newer there. Rime works without it meanwhile.
  gram = "wanxiang-lts-zh-hans.gram";
  fetchGram = pkgs.writeShellScript "fetch-rime-gram" ''
    set -eu
    dir="$HOME/.local/share/fcitx5/rime"
    mkdir -p "$dir"
    newer=()
    [ ! -e "$dir/${gram}" ] || newer=(--time-cond "$dir/${gram}")
    rm -f "$dir/${gram}.part"
    ${pkgs.curl}/bin/curl -fsSL --connect-timeout 15 --speed-time 30 --speed-limit 1024 \
      --retry 10 --retry-all-errors --retry-delay 30 --remote-time "''${newer[@]}" \
      -o "$dir/${gram}.part" "https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/${gram}"
    [ -s "$dir/${gram}.part" ] || exit 0 # nothing newer
    mv "$dir/${gram}.part" "$dir/${gram}"
    ${pkgs.fcitx5}/bin/fcitx5-remote -r || true # reload Rime so it picks the model up
  '';
in
{
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true; # niri talks to fcitx5 over Wayland, no GTK_IM_MODULE
      addons = with pkgs; [ (fcitx5-rime.override { rimeDataPkgs = [ rime-wanxiang ]; }) fcitx5-gtk ];
      settings.inputMethod = {
        GroupOrder."0" = "Default";
        "Groups/0" = { Name = "Default"; "Default Layout" = "us"; DefaultIM = "rime"; };
        "Groups/0/Items/0".Name = "keyboard-us";
        "Groups/0/Items/1".Name = "rime";
      };
    };
  };

  # Rime writes its build, learned words and the grammar model into this
  # folder, so only these files are linked.
  home-manager.users.${username} = {
    # Candidate window: the "noctalia" theme, which Noctalia writes from the
    # wallpaper's colours and which highlights the chosen word. This is the
    # user file, not /etc/xdg, because Noctalia's fcitx5 template writes the
    # user file and fcitx5 then ignores the system one (and its font). With
    # both theme lines already set here, the template leaves the file alone.
    xdg.configFile."fcitx5/conf/classicui.conf" = {
      force = true; # replaces the copy Noctalia wrote before this was managed
      text = ''
        Theme=noctalia
        DarkTheme=noctalia
        Font="Noto Sans CJK SC 16"
        MenuFont="Noto Sans CJK SC 13"
      '';
    };
    xdg.dataFile = {
      "fcitx5/rime/default.yaml".source = "${pkgs.rime-wanxiang}/share/rime-data/wanxiang_suggested_default.yaml";
      # English punctuation (, . ?) while typing Chinese. Ctrl+Shift+3 switches it.
      # @1 is ascii_punct, the second switch in wanxiang.schema.yaml.
      # Rime spots changes by file date, and Nix dates everything 1970, so the old
      # build has to be cleared by hand. The store path makes upgrades count too.
      "fcitx5/rime/wanxiang.custom.yaml" = {
        text = ''
          # ${pkgs.rime-wanxiang}
          patch:
            "switches/@1/reset": 1
        '';
        onChange = ''
          rm -f "$HOME"/.local/share/fcitx5/rime/build/*.yaml
          touch "$HOME/.local/share/fcitx5/rime" # a newer folder makes Rime check its build at login
          # Redeploy now if fcitx5 is running; fcitx5-remote -r does not do it.
          XDG_RUNTIME_DIR="/run/user/$(id -u)" ${pkgs.systemd}/bin/busctl --user call org.fcitx.Fcitx5 /controller \
            org.fcitx.Fcitx.Controller1 SetConfig sv "fcitx://config/addon/rime/deploy" s "" || true
        '';
      };
    };
    systemd.user.services.rime-gram = {
      Unit.Description = "Download the Rime grammar model";
      Service = { Type = "oneshot"; ExecStart = "${fetchGram}"; Restart = "on-failure"; RestartSec = 300; };
      Install.WantedBy = [ "default.target" ];
    };
  };

  fonts.packages = with pkgs; [
    # One family for the desktop and one for code. Plex is drawn to be read at
    # small sizes, and its plain shapes sit well beside Noto's Chinese.
    (ibm-plex.override { families = [ "sans" ]; })
    jetbrains-mono
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    wqy_zenhei
    arphic-ukai
    arphic-uming
    # Microsoft's own, so Word files keep their look and page breaks in LibreOffice.
    corefonts # Times New Roman, Arial, Courier New, Verdana, Georgia
    vista-fonts # Calibri, Cambria, Consolas, Candara
  ];
  # Latin first; Chinese falls back to Noto CJK SC.
  fonts.fontconfig.defaultFonts = {
    sansSerif = [ "IBM Plex Sans" "Noto Sans CJK SC" ];
    serif = [ "DejaVu Serif" "Noto Serif CJK SC" ];
    monospace = [ "JetBrains Mono" "Noto Sans Mono CJK SC" ];
  };

  # Same formats as Mint: English UI, Malaysian numbers, money, paper, units.
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_NUMERIC = "ms_MY.UTF-8";
    LC_MONETARY = "ms_MY.UTF-8";
    LC_PAPER = "ms_MY.UTF-8";
    LC_NAME = "ms_MY.UTF-8";
    LC_ADDRESS = "ms_MY.UTF-8";
    LC_TELEPHONE = "ms_MY.UTF-8";
    LC_MEASUREMENT = "ms_MY.UTF-8";
    LC_IDENTIFICATION = "ms_MY.UTF-8";
    LC_TIME = "en_DK.UTF-8"; # ISO 8601 dates (2026-12-15) and 24-hour time in apps
  };
}
