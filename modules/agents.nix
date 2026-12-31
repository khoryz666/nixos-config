# Shared AI agent configuration for OpenCode and Antigravity (`agy`).
# Single source of truth lives in ../agents (skills, AGENTS.md, policy.json,
# hooks); this module projects it into each harness's native paths and keeps
# third-party plugins pinned to the same flake.lock revision.
{ config, pkgs, lib, ponytail, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";
  link = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";

  policy = builtins.fromJSON (builtins.readFile ../agents/policy.json);
  opencodeBase = builtins.fromJSON (builtins.readFile ../opencode/opencode.json);

  # Resolve Nix-packaged MCP commands to store paths so non-login harnesses find them.
  mcpBins = {
    playwright-mcp = "${pkgs.playwright-mcp}/bin/playwright-mcp";
  };
  resolveBin = cmd: mcpBins.${cmd} or cmd;

  # Translate policy.permissions into OpenCode's ordered ruleset array.
  perm = action: effect: resource: { inherit action resource effect; };
  opencodePermissions =
    [ (perm "external_directory" policy.permissions.external_directory.default "*") ]
    ++ map (perm "external_directory" "allow") policy.permissions.external_directory.allow
    ++ map (perm "read" "ask") policy.permissions.read.ask
    ++ map (perm "read" "deny") policy.permissions.read.deny
    ++ map (perm "shell" "ask") policy.permissions.shell.ask;

  opencodeMcpServers = lib.mapAttrs (_: cfg: {
    type = "local";
    command = [ (resolveBin (builtins.head cfg.command)) ] ++ builtins.tail cfg.command;
  } // lib.optionalAttrs (cfg ? env) {
    environment = cfg.env;
  }) policy.mcp;

  # OpenCode gets the exact same flake-pinned ponytail commit as agy, plus any
  # OpenCode-only plugins declared in ../opencode/opencode.json (e.g. websearch;
  # agy searches natively).
  opencodeConfig = opencodeBase // {
    plugins = [ "${ponytail}/.opencode/plugins" ] ++ (opencodeBase.plugins or [ ]);
    instructions = [ "~/.config/opencode/AGENTS.md" ];
    permissions = opencodePermissions;
    mcp.servers = opencodeMcpServers;
  };

  agyMcpConfig = {
    mcpServers = lib.mapAttrs (_: cfg: {
      command = resolveBin (builtins.head cfg.command);
      args = builtins.tail cfg.command;
    } // lib.optionalAttrs (cfg ? env) {
      env = cfg.env;
    }) policy.mcp;
  };

  agyHooksConfig = {
    policy-guard = {
      PreToolUse = [
        {
          matcher = "read_file|view_file|run_command";
          hooks = [
            {
              type = "command";
              command = "${pkgs.python3}/bin/python3 ${repo}/agents/hooks/guard.py";
              timeout = 5;
            }
          ];
        }
      ];
    };
  };

  # Package a flake-pinned plugin with AGENTS.md under rules/ so agy loads its
  # ruleset as always-on alongside its skills.
  mkAgyPlugin = name: src: pkgs.runCommand "${name}-agy-plugin" { } ''
    mkdir -p $out/rules
    cp ${src}/plugin.json $out/
    cp -r --no-preserve=mode ${src}/skills $out/
    rm -f $out/skills/plugin.json
    cp ${src}/AGENTS.md $out/rules/AGENTS.md
  '';
in
{
  home.packages = [
    pkgs.opencode
    pkgs.playwright-mcp
  ];

  xdg.configFile = {
    "opencode/cli.json".source = link "opencode/cli.json";
    "opencode/AGENTS.md".source = link "agents/AGENTS.md";
    "opencode/skills".source = link "agents/skills";
    "opencode/opencode.json".text = builtins.toJSON opencodeConfig;
  };

  home.file = {
    # Cross-tool Agent Skills folder, read by both OpenCode and Antigravity (`agy`).
    ".agents/skills".source = link "agents/skills";

    # Personal Antigravity plugin: live-linked AGENTS.md plus generated MCP and
    # PreToolUse policy guard. Using a plugin avoids clobbering ~/.gemini/config/mcp_config.json.
    ".gemini/config/plugins/personal/plugin.json".text = builtins.toJSON { name = "personal"; version = "1.0.0"; };
    ".gemini/config/plugins/personal/rules/AGENTS.md".source = link "agents/AGENTS.md";
    ".gemini/config/plugins/personal/mcp_config.json".text = builtins.toJSON agyMcpConfig;
    ".gemini/config/plugins/personal/hooks.json".text = builtins.toJSON agyHooksConfig;

    ".gemini/config/plugins/ponytail".source = mkAgyPlugin "ponytail" ponytail;
  };
}
