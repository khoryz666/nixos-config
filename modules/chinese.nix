# Chinese input and fonts. Input is Rime with the Wanxiang (万象拼音) schema and
# its grammar model, which ranks whole sentences instead of single words.
# Fonts match the Linux Mint setup: Noto CJK fallback plus AR PL and WenQuanYi.
{ pkgs, ... }:
let
  # Wanxiang's sentence model (~400 MB). Rime loads it from the user folder.
  # shortcut: upstream re-uploads this under the moving "LTS" tag, so a fresh
  # machine fails the hash check after an upstream update; then run
  # nix-prefetch-url on the URL and paste the new hash here.
  wanxiangGram = pkgs.fetchurl {
    url = "https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram";
    sha256 = "1nzb5s3dd675xffnhbs422piy1nkgdc4f0zfbgjzqs5mcml5xh9z";
  };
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
      # Candidate window theme, see ../fcitx5/ayu-light. Both slots are set so
      # it stays light even though the desktop prefers dark.
      settings.addons.classicui.globalSection = {
        Theme = "ayu-light";
        DarkTheme = "ayu-light";
        Font = "Noto Sans CJK SC 12";
      };
    };
  };

  # Rime writes its build and learned words into this folder, so only these
  # two files are linked. Rime rebuilds itself when fcitx5 starts.
  home-manager.users.hongye.xdg.dataFile = {
    "fcitx5/rime/default.yaml".source = "${pkgs.rime-wanxiang}/share/rime-data/wanxiang_suggested_default.yaml";
    "fcitx5/rime/wanxiang-lts-zh-hans.gram".source = wanxiangGram;
    "fcitx5/themes/ayu-light".source = ../fcitx5/ayu-light;
  };

  fonts.packages = with pkgs; [
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    wqy_zenhei
    arphic-ukai
    arphic-uming
  ];
  # Latin text keeps the NixOS defaults; Chinese falls back to Noto CJK SC.
  fonts.fontconfig.defaultFonts = {
    sansSerif = [ "DejaVu Sans" "Noto Sans CJK SC" ];
    serif = [ "DejaVu Serif" "Noto Serif CJK SC" ];
    monospace = [ "DejaVu Sans Mono" "Noto Sans Mono CJK SC" ];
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
  };
}
