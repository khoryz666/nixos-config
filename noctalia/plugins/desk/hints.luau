--!nonstrict
-- hints: the key line along the bottom of the screen. It is always there.
--
-- INTENT
-- - Answer "what can I press now?" without a question being asked. So it shows
--   the keys of the thing that has the keyboard, and at most seven of them.
-- - Fixed place, fixed height. Only the words change, so the eye learns where to
--   look. It is never hidden, moved or made optional.
-- - Words for keys, no arrows or signs. Win / is last wherever there is room,
--   because it is the way to every other key.
--
-- What it shows, first match wins:
--   1. keys set by an open desk panel (kit.hints)
--   2. the overview
--   3. windows are open but none has the keyboard: something of Noctalia's is on
--      top, such as Open or the clipboard, and those all share the same keys
--   4. the focused app, from the table below
--   5. the desktop itself
--
-- To add an app, add a row to APPS. Find its app id with `niri msg windows`.

local kit = require("./lib/kit.luau")

local DESKTOP = {
  { "Win D", "Open" }, { "Win T", "Terminal" }, { "Win E", "Files" }, { "Win X", "Settings" },
  { "Win S", "Save" }, { "Win /", "Keys" },
}
local WINDOW = {
  { "Win Left", "Left window" }, { "Win Right", "Right window" }, { "Win R", "Width" }, { "Win Q", "Close" },
  { "Win D", "Open" }, { "Win /", "Keys" },
}
local OVERVIEW = {
  { "Arrows", "Move" }, { "Enter", "Go there" }, { "Win Q", "Close window" }, { "Win O", "Back" },
}
local OVERLAY = { { "Up Down", "Move" }, { "Enter", "Choose" }, { "Esc", "Close" } }

-- Helix shows its mode in its own status line. The desktop cannot see the mode,
-- so these are the keys that matter in all of them.
local HELIX = {
  { "i", "Type" }, { "Esc", "Stop typing" }, { "Ctrl S", "Save file" }, { "u", "Undo" },
  { "Space f", "Find file" }, { "Space ?", "All commands" }, { "Win /", "Keys" },
}
local TERMINAL = {
  { "Tab", "Complete" }, { "Up", "Last command" }, { "Ctrl R", "Search commands" },
  { "Ctrl Shift C", "Copy" }, { "Ctrl Shift V", "Paste" }, { "Win /", "Keys" },
}
local SETUP = {
  { "Up Down", "Move" }, { "Enter", "Choose" }, { "Esc", "Go back" }, { "Win Left", "Left window" }, { "Win /", "Keys" },
}
-- A log or a list of changes, in `less`.
local READER = {
  { "Up Down", "Move" }, { "Space", "Next page" }, { "/", "Find" }, { "q", "Close" }, { "Win /", "Keys" },
}
local FILES = {
  { "Enter", "Go in" }, { "Alt Up", "Go up" }, { "Ctrl F", "Find" }, { "F2", "Rename" },
  { "Del", "Trash" }, { "Ctrl L", "Go to path" }, { "Win /", "Keys" },
}
local BROWSER = {
  { "Ctrl T", "New tab" }, { "Ctrl L", "Address" }, { "Ctrl F", "Find on page" }, { "Alt Left", "Back" },
  { "Ctrl W", "Close tab" }, { "Win /", "Keys" },
}

-- { pattern for the app id in lower case, keys }. The first match wins, so the two
-- special terminals (bin/setup.sh, bin/settings.sh) come before the plain one.
local APPS = {
  { "ghostty.setup", SETUP },
  { "ghostty.reader", READER },
  { "ghostty", TERMINAL },
  { "luciole", FILES },
  { "chrome", BROWSER },
  { "firefox", BROWSER },
}

-- Nushell puts the running command in the window title, as in "~/x> hx a.nix".
local function inHelix(title)
  title = string.lower(title)
  return string.find(title, "%f[%w]hx%f[%W]") ~= nil or string.find(title, "helix", 1, true) ~= nil
end

local function choose()
  local set = noctalia.state.get("hints")
  if set ~= nil and #set > 0 then
    return set
  end
  local focus = noctalia.state.get("focus")
  if focus == nil then
    return DESKTOP
  end
  if focus.overview then
    return OVERVIEW
  end
  if focus.app == "" then
    return focus.windows > 0 and OVERLAY or DESKTOP
  end
  local app = string.lower(focus.app)
  for _, entry in APPS do
    if string.find(app, entry[1], 1, true) then
      if entry[2] == TERMINAL and inHelix(focus.title) then
        return HELIX
      end
      return entry[2]
    end
  end
  return WINDOW
end

local function draw()
  local children = {}
  for _, hint in choose() do
    table.insert(children, ui.row({ key = hint[1], gap = 7, align = "center" }, {
      kit.caps(hint[1]),
      ui.label({ text = hint[2], fontSize = 13, color = "on_surface_variant" }),
    }))
  end
  layer.render(ui.row({ fill = "surface", paddingH = 18, gap = 24, align = "center", flexGrow = 1 }, children))
end

noctalia.state.watch("hints", draw)
noctalia.state.watch("focus", draw)
draw()
