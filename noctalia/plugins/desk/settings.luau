--!nonstrict
-- settings: Win+X. Five groups on the left, their rows on the right.
--
-- INTENT
-- - The value beside a row often answers the question without opening it.
-- - Moving through the groups shows their rows at once. Enter or Right goes in,
--   Left comes back. That is the whole of it.
-- - Rows and names are in lib/settings.luau, what they open in bin/settings.sh.

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")
local settings = require("./lib/settings.luau")

local values = {}
local group = 1
local k

local function openRow(row)
  return function()
    run.go({ "settings", row.id })
    if not row.still then
      panel.close()
    end
  end
end

local function goIn()
  for _, row in settings.rows do
    if row.group == group then
      k:focus(row.id)
      break
    end
  end
  k.draw()
end

local function draw()
  k:start()
  local left, right = {}, {}
  for i, name in settings.groups do
    table.insert(left, k:row({ id = "group" .. i, name = name, chosen = i == group, enter = function()
      group = i -- a click can land on a group that is not open yet
      goIn()
    end }))
  end
  for _, row in settings.rows do
    if row.group == group then
      table.insert(right, k:row({
        id = row.id, name = row.name, value = row.value and values[row.value] or nil, height = 48, enter = openRow(row),
      }))
    end
  end
  k:finish(ui.row({ gap = 20, flexGrow = 1 }, {
    ui.column({ gap = 2, width = 220 }, kit.list(
      ui.row({ paddingH = 12, paddingV = 10 }, { ui.label({ text = "Settings", fontSize = 16, fontWeight = "semibold" }) }),
      table.unpack(left)
    )),
    ui.column({ gap = 2, flexGrow = 1 }, kit.list(
      ui.row({ paddingH = 12, paddingV = 6 }, { kit.title(settings.groups[group]) }),
      table.unpack(right)
    )),
  }), "group" .. group)
end
k = kit.new(draw)

function onOpen()
  kit.hints({ { "Up Down", "Move" }, { "Right", "Go in" }, { "Left", "Go back" }, { "Enter", "Open" }, { "Esc", "Close" } })
  draw()
  run.json({ "settings", "values" }, function(read)
    values = read or {}
    draw()
  end)
end

function onClose()
  kit.hints()
end

function onKey(chord, pressed)
  if not pressed then
    return
  end
  local inGroups = string.sub(k.current or "", 1, 5) == "group"
  if chord == "right" then
    if inGroups then
      goIn()
    end
    return
  elseif chord == "left" then
    if not inGroups then
      k:focus("group" .. group)
      draw()
    end
    return
  elseif inGroups and (chord == "up" or chord == "down") then
    -- Stay in the left column. Tab still walks on into the rows.
    group = (group - 1 + (chord == "down" and 1 or -1)) % #settings.groups + 1
    k:focus("group" .. group)
    draw()
    return
  end
  k:key(chord, pressed)
  local index = string.match(k.current or "", "^group(%d)$")
  if index ~= nil and tonumber(index) ~= group then
    group = tonumber(index)
    draw()
  end
end
