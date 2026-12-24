--!nonstrict
-- open: what Open (Win) finds besides apps.
--
-- INTENT
-- - One box for everything: apps (Noctalia's own), settings, actions, Bluetooth
--   devices by name, and new programs with "add NAME".
-- - Apps come first. These results only join in once two letters are typed, and
--   score a little lower than an app that matches as well.
-- - No prefix to learn. The plain word is enough.

local run = require("./lib/run.luau")
local settings = require("./lib/settings.luau")

local ACTIONS = {
  { id = "none", title = "Add a program", also = "install new app software package", about = "Type add and its name, such as add blender", glyph = "package" },
  { id = "panel:save", title = "Save changes", also = "apply commit push rebuild", glyph = "device-floppy" },
  { id = "session:lock", title = "Lock", also = "", glyph = "lock" },
  { id = "session:suspend", title = "Sleep", also = "suspend", glyph = "moon" },
  { id = "session:reboot", title = "Restart", also = "reboot", glyph = "refresh" },
  { id = "session:shutdown", title = "Shut down", also = "power off", glyph = "power" },
  { id = "session:logout", title = "Log out", also = "sign out", glyph = "logout" },
}

local devices = {}
local devicesRead = 0

-- Read ahead, so the names are there on the next letter. Half a minute is fresh
-- enough: only names and "connected" are used.
local function readDevices()
  if noctalia.nowMs() - devicesRead < 30000 then
    return
  end
  devicesRead = noctalia.nowMs()
  run.json({ "bt", "list" }, function(value)
    devices = value ~= nil and value.devices or {}
  end)
end

local function score(text, name, also)
  local best = noctalia.fuzzyScore(text, name)
  local other = also ~= "" and noctalia.fuzzyScore(text, also) or nil
  if other ~= nil then
    other *= 0.6
  end
  if best == nil then
    return other
  end
  return math.max(best, other or best)
end

local function searchPrograms(query, name)
  if name == "" then
    launcher.setResults(query, { { id = "none", title = "Add a program", subtitle = "Type its name", glyph = "package" } })
    return
  end
  run.json({ "add-program", "search", name }, function(value)
    local results = {}
    if value ~= nil and not value.ready then
      run.go({ "add-program", "index" })
      results = { { id = "none", title = "Getting the list of programs", subtitle = "Ready in a minute or two", glyph = "package" } }
    elseif value ~= nil then
      for i, program in value.found do
        table.insert(results, {
          id = "add:" .. program.name, title = program.name, subtitle = program.about,
          glyph = "package", score = 1000 - i,
        })
      end
      if #results == 0 then
        results = { { id = "none", title = `Nothing called {name}`, subtitle = "Try a shorter word", glyph = "package" } }
      end
    end
    launcher.setResults(query, results)
  end)
end

function onQuery(query)
  local text = string.lower(noctalia.string.trim(query))
  readDevices()
  local program = string.match(text, "^add%s+(.*)$")
  if program ~= nil or text == "add" then
    searchPrograms(query, program or "")
    return
  end
  if #text < 2 then
    launcher.setResults(query, {})
    return
  end
  local results = {}
  for _, row in settings.rows do
    local s = score(text, row.name, row.also or "")
    if s ~= nil then
      table.insert(results, { id = "setting:" .. row.id, title = row.name, subtitle = "Setting", glyph = "settings", score = s * 0.9 })
    end
  end
  for _, action in ACTIONS do
    local s = score(text, action.title, action.also)
    if s ~= nil then
      table.insert(results, { id = action.id, title = action.title, subtitle = action.about or "Action", glyph = action.glyph, score = s * 0.9 })
    end
  end
  for _, device in devices do
    local s = score(text, device.name, device.kind)
    if s ~= nil then
      table.insert(results, {
        id = (device.on and "off:" or "on:") .. device.id,
        title = device.name,
        subtitle = device.on and "Disconnect" or "Connect",
        glyph = "bluetooth",
        score = s,
      })
    end
  end
  launcher.setResults(query, results)
end

local function connect(verb, id)
  noctalia.osd.show("bluetooth", verb == "connect" and "Connecting" or "Disconnecting")
  run.json({ "bt", verb, id }, function(ok)
    devicesRead = 0
    if ok ~= nil then
      noctalia.osd.show("bluetooth", verb == "connect" and "Connected" or "Disconnected")
    else
      noctalia.osd.show("bluetooth-off", "It did not answer", { inactive = true })
    end
  end)
end

function onActivate(id)
  local kind, rest = string.match(id, "^(%w+):(.*)$")
  if kind == "setting" then
    run.go({ "settings", rest })
  elseif kind == "panel" then
    noctalia.togglePanel("hongye/desk:" .. rest)
  elseif kind == "session" then
    run.go({ "noctalia", "msg", "session", rest })
  elseif kind == "on" then
    connect("connect", rest)
  elseif kind == "off" then
    connect("disconnect", rest)
  elseif kind == "add" then
    run.json({ "add-program", "add", rest }, function(_, err)
      if err ~= nil then
        noctalia.notifyError(`Could not add {rest}`, err)
        return
      end
      noctalia.notify(`Added {rest}`, "Press Win S to install it.")
      run.refresh()
    end)
  end
end
