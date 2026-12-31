--!nonstrict
-- keys: Win+/. Eighteen keys to learn, and a search through all of them.
--
-- INTENT
-- - The first screen fits in one look. It is chosen by hand for someone new, so
--   resist adding to it: a longer list teaches less.
-- - The search covers the first screen and all of niri/config.kdl, and BROWSER below. The words for niri come from
--   hotkey-overlay-title or from the comment at the end of the line there. Give
--   every new bind one of the two.

local kit = require("./lib/kit.luau")

local CONFIG = (noctalia.getenv("HOME") or "") .. "/nixos-config/niri/config.kdl"

local ESSENTIAL = {
  { "Every day", {
    { "Win", "Open anything" }, { "Win T", "Terminal" }, { "Win E", "Files" }, { "Win X", "Settings" }, { "Win N", "Notices" },
  } },
  { "Windows", {
    { "Win Left", "Window on the left" }, { "Win Right", "Window on the right" }, { "Win R", "Change width" }, { "Win Q", "Close" },
  } },
  { "Spaces", {
    { "Win 1", "Go to space 1, up to 9" }, { "Win Ctrl 1", "Move window to space 1" }, { "Alt Tab", "Last window" }, { "Win O", "See everything" },
  } },
  { "System", {
    { "Win S", "Save the system" }, { "Win B", "Bluetooth" }, { "Win Ctrl V", "Clipboard" }, { "Print", "Screenshot" }, { "Win Alt L", "Lock" },
  } },
}

-- Vimium, in Firefox and Chrome (modules/software.nix). Search only: type "browser".
local BROWSER = {
  { "F", "Browser: show letters on every link, type them to open it" }, { "Shift F", "Browser: open a link in a new tab" },
  { "?", "Browser: list all keys on the page" }, { "J", "Browser: scroll down" }, { "K", "Browser: scroll up" },
  { "D", "Browser: half a page down" }, { "U", "Browser: half a page up" }, { "Shift H", "Browser: back" }, { "Shift L", "Browser: forward" },
  { "O", "Browser: open an address, bookmark or history" }, { "Shift T", "Browser: find an open tab" },
  { "X", "Browser: close tab" }, { "Shift X", "Browser: reopen closed tab" }, { "G I", "Browser: go to the text box" },
  { "Esc", "Browser: leave the text box, so these keys work" },
}

-- XKB names that a person would not recognise on the keyboard.
local NAMES = {
  Slash = "/", Comma = ",", Period = ".", Minus = "Minus", Equal = "Plus", BracketLeft = "[", BracketRight = "]",
  Page_Up = "PageUp", Page_Down = "PageDown", XF86AudioRaiseVolume = "VolumeUp", XF86AudioLowerVolume = "VolumeDown",
  XF86AudioMute = "Mute", XF86AudioMicMute = "MicMute", XF86AudioPlay = "Play", XF86AudioStop = "Stop",
  XF86AudioPrev = "Previous", XF86AudioNext = "Next", XF86MonBrightnessUp = "BrightnessUp", XF86MonBrightnessDown = "BrightnessDown",
  XF86Launch9 = "Win", -- a tap of Win, from keyd
}

local k
local all = nil
local allMtime = nil

local MAX_RESULTS = 24

-- One bind is one line: KEYS options { action; } // comment
local function readAll()
  local out, known = {}, {}
  local function push(keys, about)
    table.insert(out, { keys, about, string.lower(keys .. " " .. about) })
  end
  -- The first screen too: Alt Tab is niri's own and is in no file.
  for _, group in ESSENTIAL do
    for _, entry in group[2] do
      push(entry[1], entry[2])
      known[entry[1]] = true
    end
  end
  for _, entry in BROWSER do
    push(entry[1], entry[2])
  end
  local text = noctalia.readFile(CONFIG) or ""
  local start = string.find(text, "\nbinds {", 1, true)
  local stop = start and string.find(text, "\n}", start, true)
  local block = start and string.sub(text, start + 8, stop and stop - 1 or #text) or ""
  for line in string.gmatch(block, "[^\n]+") do
    if not string.find(line, "^%s*//") then
      local brace = string.find(line, "{", 1, true)
      if brace ~= nil then
        local chord = string.match(string.sub(line, 1, brace - 1), "^%s*([%w_+]+)")
        local rest = string.sub(line, brace - 1)
        if chord ~= nil and not string.find(chord, "Wheel", 1, true) then
          local parts = {}
          for part in string.gmatch(chord, "[^+]+") do
            table.insert(parts, NAMES[part] or part)
          end
          local keys = table.concat(parts, " ")
          if not known[keys] then
            local about = string.match(line, 'hotkey%-overlay%-title="([^"]*)"')
              or string.match(rest, "}%s*//%s*(.+)$")
              or string.gsub(string.match(rest, "{%s*(.-);?%s*}") or "", "-", " ")
            push(keys, string.upper(string.sub(about, 1, 1)) .. string.sub(about, 2))
          end
        end
      end
    end
  end
  return out
end

local function loadAll()
  local info = noctalia.fileInfo(CONFIG)
  local mtime = info and info.mtime or nil
  if all ~= nil and mtime ~= nil and mtime == allMtime then
    return all
  end
  allMtime = mtime
  all = readAll()
  return all
end

local function line(entry, lit, searchable)
  return ui.row({ key = entry[1], gap = 10, align = "center", minHeight = 34, paddingH = 8, radius = 8, fill = lit and "surface_container_highest" or nil }, kit.list(
    searchable and ui.box({ width = 3, height = 16, radius = 2, fill = lit and "primary" or nil }) or nil,
    ui.row({ width = 164, align = "center" }, { kit.caps(entry[1], lit) }),
    ui.label({ text = entry[2], fontSize = 14, maxLines = 1, flexGrow = 1, color = "on_surface" })
  ))
end

local function section(group)
  local rows = {
    ui.label({ text = group[1], fontSize = 14, fontWeight = "semibold", color = "on_surface_variant" }),
    kit.line(),
  }
  for _, entry in group[2] do
    table.insert(rows, line(entry))
  end
  return ui.column({ gap = 4, flexGrow = 1, width = 370 }, rows)
end

local function body(query)
  if query == "" then
    return ui.column({ gap = 18 }, {
      ui.row({ gap = 30 }, { section(ESSENTIAL[1]), section(ESSENTIAL[2]) }),
      ui.row({ gap = 30 }, { section(ESSENTIAL[3]), section(ESSENTIAL[4]) }),
    })
  end
  all = all or loadAll()
  local rows, total = {}, 0
  for _, entry in all do
    if string.find(entry[3], query, 1, true) then
      total += 1
      if #rows < MAX_RESULTS then
        table.insert(rows, line(entry, k:add(entry[1], {}), true)) -- an item, so Down scrolls to it
      end
    end
  end
  if #rows == 0 then
    return ui.column({ gap = 4 }, {
      ui.label({ text = `No key for {query}`, fontSize = 14, fontWeight = "medium" }),
      kit.text("Try what it does, such as move or screenshot."),
    })
  end
  if total > MAX_RESULTS then
    table.insert(rows, ui.row({ paddingH = 12, paddingV = 6 }, {
      kit.text(`Showing {MAX_RESULTS} of {total} keys. Type more to narrow.`, { fontSize = 13 }),
    }))
  end
  return ui.scroll({ gap = 2, flexGrow = 1, revealKey = k.current }, rows)
end

local function draw()
  k:start()
  local field = k:input({
    id = "find",
    placeholder = "Find any key",
    change = function()
      k.draw()
    end,
    enter = function() end,
  })
  k:finish(ui.column({ gap = 22, flexGrow = 1, padding = 8 }, {
    field,
    body(string.lower(noctalia.string.trim(k.values.find or ""))),
  }))
end
k = kit.new(draw)

function onOpen()
  loadAll() -- cached by mtime so open and the first keystroke stay within CPU budget
  k.values.find = ""
  k.current = "find"
  k.rev += 1
  draw()
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
