# Home Manager for hongye. Links files from the app folders in this repo.
# Single files are linked, not whole folders, because helix, nushell and
# opencode write runtime files (grammars, history, sessions) next to them.
{ pkgs, ... }:
{
  imports = [ ../nautilus/home.nix ];

  home.packages = [ pkgs.opencode pkgs.gh ];

  xdg.configFile = {
    "git/config".source = ../git/config;
    "helix/config.toml".source = ../helix/config.toml;
    "helix/languages.toml".source = ../helix/languages.toml;
    "nushell/config.nu".source = ../nushell/config.nu;
    "nushell/env.nu".source = ../nushell/env.nu;
    "niri/config.kdl".source = ../niri/config.kdl;
    "opencode/opencode.json".source = ../opencode/opencode.json;
    "opencode/cli.json".source = ../opencode/cli.json;
    "opencode/agents".source = ../opencode/agents;
    "opencode/commands".source = ../opencode/commands;
    "opencode/skills".source = ../opencode/skills;
    "wezterm/wezterm.lua".source = ../wezterm/wezterm.lua;
    "waybar/config.jsonc".source = ../waybar/config.jsonc;
    "waybar/style.css".source = ../waybar/style.css;
    "fuzzel/fuzzel.ini".source = ../fuzzel/fuzzel.ini;
    "swaylock/config".source = ../swaylock/config;
  };

  # ayu is dark: dark GTK 3 theme, libadwaita dark mode, yellow accent (#e6b450).
  gtk = {
    enable = true;
    theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
  };
  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    accent-color = "yellow";
  };

  home.stateVersion = "27.05";
}
