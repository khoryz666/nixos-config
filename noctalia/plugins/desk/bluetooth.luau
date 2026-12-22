--!nonstrict
-- bluetooth: Win+B. Connect, disconnect, add and forget.
--
-- INTENT
-- - Win+B then Enter connects the headphones. That is the common case, so the
--   list opens with the focus on a device and Enter does the obvious thing.
-- - A device that does not answer is told in words, on its own row, and the list
--   stays usable.
-- - Forgetting takes Del twice. Pairing again is a nuisance, not a loss, so one
--   confirmation in place is enough.
--
-- Views: list, add (looking for new ones), pair (a conversation with one).

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local k
local view = "list"
local isOpen = false
local data = nil
local busy = nil -- address being connected
local failed = nil -- the device that did not answer
local forget = nil -- address asked to be forgotten once
local found = { found = {}, unnamed = 0 }
local pairing = nil -- { name, state, code, error }

local LIST = { { "Up Down", "Move" }, { "Enter", "Connect or disconnect" }, { "Del", "Forget" }, { "Esc", "Close" } }

local function read()
  run.json({ "bt", "list" }, function(value)
    data = value or { adapter = false, power = false, devices = {} }
    k.draw()
  end)
end

local function toggle(device)
  return function()
    if busy ~= nil then
      return
    end
    busy, failed, forget = device.id, nil, nil
    k.draw()
    run.json({ "bt", device.on and "disconnect" or "connect", device.id }, function(ok)
      busy = nil
      if ok == nil then
        failed = device
      end
      read()
    end)
  end
end

local function drop(device)
  return function()
    if forget ~= device.id then
      forget = device.id
      k.draw()
      return
    end
    forget = nil
    run.json({ "bt", "forget", device.id }, read)
  end
end

local function power(on)
  return function()
    run.json({ "bt", "power", on and "on" or "off" }, function()
      read()
      run.refresh()
    end)
  end
end

-- Looks again and again while the view is open.
local function look()
  if not isOpen or view ~= "add" then
    return
  end
  run.json({ "bt", "scan" }, function(value)
    if value ~= nil and view == "add" then
      found = value
      k.draw()
      look()
    end
  end)
end

local function show(name)
  return function()
    view = name
    if name == "add" then
      found = { found = {}, unnamed = 0 }
      kit.hints({ { "Up Down", "Move" }, { "Enter", "Add and connect" }, { "Esc", "Close" } })
      look()
    else
      kit.hints(LIST)
      read()
    end
    k.draw()
  end
end

local function startPairing(device)
  return function()
    view = "pair"
    pairing = { name = device.name, state = "wait" }
    kit.hints({ { "Tab", "Next" }, { "Enter", "Choose" }, { "Esc", "Close" } })
    k.draw()
    noctalia.runStream(`bt pair {device.id}`, function(text) -- an address: only hex and colons
      local step = noctalia.json.decode(text)
      if step == nil then
        return
      end
      if step.state == "done" then
        show("list")()
        return
      end
      pairing = { name = device.name, state = step.state, code = step.code, error = step.error }
      k.draw()
    end)
  end
end

local function answer(word)
  return function()
    run.go({ "bt", "answer", word })
    pairing.state = "wait"
    k.draw()
  end
end

local function listView()
  if data == nil then
    return ui.column({ gap = 18 }, { kit.head("Bluetooth", "Looking") })
  elseif not data.adapter then
    return ui.column({ gap = 18 }, { kit.head("Bluetooth", "This laptop has no Bluetooth, or it is turned off in the firmware.") })
  elseif not data.power then
    return ui.column({ gap = 18 }, {
      kit.head("Bluetooth is off", "Your devices are kept."),
      k:buttons({ id = "power", text = "Turn on", enter = power(true) }),
    })
  end
  local rows = {}
  for _, device in data.devices do
    local value = "Not connected"
    local dot = "outline"
    if forget == device.id then
      value = "Del again to forget"
      dot = kit.STOP
    elseif busy == device.id then
      value = device.on and "Disconnecting" or "Connecting"
      dot = kit.WAIT
    elseif failed ~= nil and failed.id == device.id then
      value = "Did not answer"
      dot = kit.STOP
    elseif device.on then
      value = device.battery ~= "" and `Connected, {device.battery}%` or "Connected"
      dot = kit.SAFE
    end
    table.insert(rows, k:row({
      id = device.id, name = device.name, nameWidth = 210, about = device.kind, dot = dot, value = value,
      height = 50, enter = toggle(device), delete = drop(device),
    }))
  end
  local about = failed ~= nil and `{failed.name} did not answer. Turn it on and bring it closer.`
    or #rows == 0 and "No devices yet. Add your first one."
    or nil
  return ui.column({ gap = 18, paddingV = 6 }, {
    kit.head("Bluetooth", about),
    ui.column({ gap = 2 }, rows),
    k:buttons({ id = "add", text = "Add a device", enter = show("add") }, false, { id = "power", text = "Turn off", enter = power(false) }),
  })
end

local function addView()
  local rows = {}
  for _, device in found.found do
    table.insert(rows, k:row({ id = device.id, name = device.name, value = device.kind, height = 50, enter = startPairing(device) }))
  end
  return ui.column({ gap = 18, paddingV = 6 }, kit.list(
    kit.head("Add a device", "Put it in pairing mode. It shows up here."),
    #rows > 6 and ui.column({ height = 320, clip = true }, { ui.scroll({ gap = 2, flexGrow = 1, revealKey = "row-" .. (k.current or "") }, rows) })
      or ui.column({ gap = 2 }, rows),
    found.unnamed > 0 and ui.row({ paddingH = 12 }, { kit.text(`{found.unnamed} with no name are hidden.`) }) or nil,
    k:buttons({ id = "stop", text = "Stop looking", enter = show("list") })
  ))
end

local function pairView()
  local state = pairing.state
  if state == "failed" then
    return ui.column({ gap = 18, paddingV = 6 }, {
      kit.head(`Could not add {pairing.name}`, pairing.error),
      k:buttons({ id = "again", text = "Look again", enter = show("add") }, { id = "list", text = "Back", enter = show("list") }),
    })
  end
  local code = pairing.code ~= nil and pairing.code ~= ""
    and ui.row({ paddingH = 12 }, { ui.column({ flexGrow = 1 }, { kit.well({
      ui.label({ text = pairing.code, fontSize = 40, fontWeight = "medium", fontFamily = "monospace" }),
    }) }) })
    or nil
  if state == "confirm" then
    return ui.column({ gap = 18, paddingV = 6 }, kit.list(
      kit.head(`Does {pairing.name} show this?`),
      code,
      k:buttons({ id = "yes", text = "Yes, it matches", enter = answer("yes") }, { id = "no", text = "No", enter = answer("no") })
    ))
  elseif state == "code" then
    return ui.column({ gap = 18, paddingV = 6 }, kit.list(kit.head(`Type this on {pairing.name}`, "Then press Enter on it."), code))
  end
  return ui.column({ gap = 18, paddingV = 6 }, { kit.head(`Adding {pairing.name}`, "This takes a few seconds.") })
end

local function draw()
  if not isOpen then
    return
  end
  k:start()
  k:finish(view == "add" and addView() or view == "pair" and pairView() or listView())
end
k = kit.new(draw)

function onOpen()
  isOpen = true
  view, busy, failed, forget = "list", nil, nil, nil
  k.current = nil
  kit.hints(LIST)
  draw()
  read()
end

function onClose()
  isOpen = false
  view = "list" -- ends the search
  kit.hints()
end

function onKey(chord, pressed)
  if pressed and chord ~= "del" then
    forget = nil
  end
  k:key(chord, pressed)
end
