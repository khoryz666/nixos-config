local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- Written by Noctalia from the wallpaper to ~/.config/wezterm/colors.
config.color_scheme = "Noctalia"
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false
config.window_padding = { left = 8, right = 8, top = 8, bottom = 8 }

return config
