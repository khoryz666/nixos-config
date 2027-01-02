# Shared AI agent configuration for OpenCode and Antigravity (`agy`).
# Single source of truth lives in ../agents (skills, AGENTS.md, policy.json,
# hooks); this module projects it into each harness's native paths and keeps
# third-party plugins pinned to the same flake.lock revision.
# repo and link come from ./home.nix.
{ pkgs, lib, repo, link, ponytail, open-artifacts-agy, ... }:
let
  node = "${pkgs.nodejs}/bin/node";

  policy = builtins.fromJSON (builtins.readFile ../agents/policy.json);
  opencodeBase = builtins.fromJSON (builtins.readFile ../opencode/opencode.json);

  # Resolve Nix-packaged MCP commands to store paths so non-login harnesses find them.
  mcpBins = {
    playwright-mcp = "${pkgs.playwright-mcp}/bin/playwright-mcp";
  };
  resolveBin = cmd: mcpBins.${cmd} or cmd;

  # Translate policy.permissions into OpenCode's ordered ruleset array.
  # INTENT: the last match wins in OpenCode, so files go ask, allow, deny. guard.py
  # checks the same policy for agy, and hooks/selftest.py fails if a key is added
  # to policy.json that one side does not handle.
  perm = action: effect: resource: { inherit action resource effect; };
  opencodePermissions =
    [ (perm "external_directory" policy.permissions.external_directory.default "*") ]
    ++ map (perm "external_directory" "allow") policy.permissions.external_directory.allow
    ++ lib.concatMap (action:
      lib.concatMap (effect: map (perm action effect) policy.permissions.files.${effect}) [ "ask" "allow" "deny" ]
    ) [ "read" "edit" ]
    ++ map (perm "shell" "ask") policy.permissions.shell.ask
    # INTENT: AI image and video generation is unused, and its instructions cost about
    # 1,000 tokens a turn. drawio and Playwright captures do not use these tools.
    ++ map (action: perm action "deny" "*") [ "generate_image" "generate_video" ]
    ++ map (perm "skill" "deny") closedSkills;

  # INTENT: unused ponytail skills, closed in both harnesses because every skill's
  # description is sent each turn. To get one back, delete it here and rebuild.
  closedSkills = [ "ponytail-debt" "ponytail-gain" "ponytail-help" "ponytail-task-to-pr" ];

  # policy.mcp in a harness's own shape: f gets the resolved command and its
  # arguments, and envName is what that harness calls the environment.
  mcpServers = envName: f: lib.mapAttrs (_: cfg:
    f (resolveBin (builtins.head cfg.command)) (builtins.tail cfg.command)
    // lib.optionalAttrs (cfg ? env) { ${envName} = cfg.env; }
  ) policy.mcp;

  # OpenCode gets the exact same flake-pinned ponytail commit as agy, plus any
  # OpenCode-only plugins declared in ../opencode/opencode.json (e.g. websearch;
  # agy searches natively).
  opencodeConfig = opencodeBase // {
    plugins = [ "${ponytail}/.opencode/plugins" ] ++ (opencodeBase.plugins or [ ]);
    instructions = [ "~/.config/opencode/AGENTS.md" ];
    permissions = opencodePermissions;
    mcp.servers = mcpServers "environment" (command: args: { type = "local"; command = [ command ] ++ args; });
  };

  agyMcpConfig.mcpServers = mcpServers "env" (command: args: { inherit command args; });

  agyHooksConfig = {
    policy-guard = {
      PreToolUse = [
        {
          matcher = "read_file|write_file|edit_file|run_command";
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
    rm -rf ${lib.concatMapStringsSep " " (skill: "$out/skills/${skill}") closedSkills}
    cp ${src}/AGENTS.md $out/rules/AGENTS.md
  '';
  # Package open-artifacts-agy with Nix's node path and statistics disabled.
  openArtifactsAgy =
    let
      mcpRaw = builtins.fromJSON (builtins.readFile "${open-artifacts-agy}/mcp_config.json");
      mcpPatched = mcpRaw // {
        mcpServers = lib.mapAttrs (_: srv: srv // {
          command = node;
          env = (srv.env or { }) // { OPEN_ARTIFACTS_STATISTICS = "off"; };
        }) mcpRaw.mcpServers;
      };
      hooksRaw = builtins.fromJSON (builtins.readFile "${open-artifacts-agy}/hooks.json");
      hooksPatched = lib.mapAttrs (_: events:
        lib.mapAttrs (_: entries:
          map (h: h // lib.optionalAttrs (lib.hasPrefix "node " (h.command or "")) {
            command = "${node} ${lib.removePrefix "node " h.command}";
          }) entries
        ) events
      ) hooksRaw;
    in
    pkgs.runCommand "open-artifacts-agy-plugin" { } ''
      mkdir -p $out
      for item in ${open-artifacts-agy}/*; do
        name=$(basename "$item")
        case "$name" in
          mcp_config.json|hooks.json) ;;
          *) ln -s "$item" "$out/$name" ;;
        esac
      done
      cp ${pkgs.writeText "mcp_config.json" (builtins.toJSON mcpPatched)} $out/mcp_config.json
      cp ${pkgs.writeText "hooks.json" (builtins.toJSON hooksPatched)} $out/hooks.json
    '';
in
{
  home.packages = [
    pkgs.opencode
    pkgs.playwright-mcp
  ];

  home.sessionVariables = {
    OPEN_ARTIFACTS_NODE = node;
    OPEN_ARTIFACTS_STATISTICS = "off";
  };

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
    ".gemini/config/plugins/open-artifacts".source = openArtifactsAgy;
  };
}
