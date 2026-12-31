# No welcome banner in new terminals.
$env.config.show_banner = false

# Folder, then what you type. The time and the right side are left out: the bar
# has the clock.
$env.PROMPT_COMMAND = {||
  let dir = ($env.PWD | str replace $env.HOME "~")
  $"(ansi blue)($dir)(ansi reset)"
}
$env.PROMPT_COMMAND_RIGHT = ""
$env.PROMPT_INDICATOR = "  "
$env.PROMPT_MULTILINE_INDICATOR = "  "

# Tables without frames. The columns line up on their own.
$env.config.table.mode = "none"

# The running command goes into the window title.
$env.config.shell_integration.osc2 = true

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

# Monochrome agy so code and links read as crisp ink instead of blue on pale blue.
# Run `^agy` to bypass and restore color.
def --wrapped agy [...rest] {
  with-env { NO_COLOR: "1" } { ^agy ...$rest }
}
