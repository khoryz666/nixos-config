# No welcome banner in new terminals.
$env.config.show_banner = false

# Folder, branch inside git repos, then a caret that turns red after an error.
# The time and the right side are left out: the bar has the clock.
$env.PROMPT_COMMAND = {||
  let dir = ($env.PWD | str replace $env.HOME "~")
  let branch = (do { ^git rev-parse --abbrev-ref HEAD } | complete)
  let git = if $branch.exit_code == 0 {
    $" (ansi blue)($branch.stdout | str trim)(ansi reset)"
  } else { "" }
  $"(ansi dark_gray)($dir)(ansi reset)($git)"
}
$env.PROMPT_COMMAND_RIGHT = ""
$env.PROMPT_INDICATOR = {||
  if ($env.LAST_EXIT_CODE? | default 0) != 0 {
    $" (ansi light_red)›(ansi reset) "
  } else {
    " › "
  }
}
$env.PROMPT_MULTILINE_INDICATOR = "   "

# Tables without frames. The columns line up on their own.
$env.config.table.mode = "none"

# Keep syntax errors and search matches readable in both light and dark modes
# (Nushell's defaults put dark ink on red background in light mode).
$env.config.color_config.shape_garbage = "red_bold"
$env.config.color_config.search_result = { attr: "r" }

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

# agy laid out like opencode: full screen, answers first, tool calls folded (Ctrl+O
# opens them). Its colours are the wallpaper's, from noctalia/templates/agy.json.
# INTENT: the look is tracked in agents/agy.json and passed for the session, because agy
# writes its own settings.json (model, trusted folders) and that must stay out of git.
# Subcommands such as `agy mcp list` get no flag. `^agy` bypasses all of this.
def --wrapped agy [...rest] {
  let session = ($rest | is-empty) or ($rest | first | into string | str starts-with "-")
  let look = if $session {
    ["--settings" ($nu.home-dir | path join "nixos-config/agents/agy.json")]
  } else { [] }
  if $session {
    # --settings rejects custom colour schemes, so the tracked one goes in agy's file.
    let file = $nu.home-dir | path join ".gemini/antigravity-cli/settings.json"
    let current = try {
      if ($file | path exists) { open --raw $file | from json } else { {} }
    } catch { null }
    if ($current != null) and ($current.colorScheme? != "noctalia") {
      mkdir ($file | path dirname)
      $current | upsert colorScheme "noctalia" | to json | save -f $file
    }
  }
  ^agy ...$look ...$rest
}
