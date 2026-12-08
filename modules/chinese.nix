# Chinese input and fonts, matching the Linux Mint setup: US keyboard + Pinyin,
# Noto CJK as the Chinese fallback, plus AR PL and WenQuanYi fonts.
{ pkgs, ... }:
{
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5 = {
      waylandFrontend = true; # niri talks to fcitx5 over Wayland, no GTK_IM_MODULE
      addons = with pkgs; [ qt6Packages.fcitx5-chinese-addons fcitx5-gtk ];
      settings.inputMethod = {
        GroupOrder."0" = "Default";
        "Groups/0" = { Name = "Default"; "Default Layout" = "us"; DefaultIM = "pinyin"; };
        "Groups/0/Items/0".Name = "keyboard-us";
        "Groups/0/Items/1".Name = "pinyin";
      };
    };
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
