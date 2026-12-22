local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- Written by Noctalia from the wallpaper to ~/.config/wezterm/colors.
config.color_scheme = "Noctalia"
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false
config.window_padding = { left = 14, right = 14, top = 12, bottom = 12 }
config.font = wezterm.font 'JetBrains Mono'
config.font_size = 12
-- niri closes the window, and nushell keeps no work that could be lost.
config.window_close_confirmation = 'NeverPrompt'
-- `hx` and the running command in the window title tell the key line
-- (noctalia/plugins/desk/hints.luau) what is on screen.

return config
