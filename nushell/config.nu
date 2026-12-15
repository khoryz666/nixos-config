# No welcome banner in new terminals.
$env.config.show_banner = false

# direnv: load .envrc on every prompt (installed by nixos-config, with nix-direnv)
$env.config.hooks.pre_prompt = ($env.config.hooks.pre_prompt? | default [] | append {||
  if (which direnv | is-empty) { return }
  direnv export json | from json | default {} | load-env
  if 'ENV_CONVERSIONS' in $env and 'PATH' in $env.ENV_CONVERSIONS {
    $env.PATH = do $env.ENV_CONVERSIONS.PATH.from_string $env.PATH
  }
})

# ISO 8601 dates, also in tables (default there is "2 days ago").
$env.config.datetime_format = { normal: "%Y-%m-%d %H:%M:%S", table: "%Y-%m-%d %H:%M:%S" }
