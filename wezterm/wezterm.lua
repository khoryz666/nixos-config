local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- WezTerm's built-in ayu scheme, same background (#0f1419) as Helix ayu_dark.
config.color_scheme = 'ayu'
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false
config.window_padding = { left = 8, right = 8, top = 8, bottom = 8 }

return config
