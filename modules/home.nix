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
  };

  home.stateVersion = "27.05";
}
