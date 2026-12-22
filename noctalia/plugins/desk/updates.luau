--!nonstrict
-- updates: new versions of every program, as a save like any other.
--
-- INTENT
-- - An update is saved and sent like an edit, so the other laptop gets the very
--   same versions. That is the point of pinning them.
-- - It starts only when nothing else is unsaved, because one save should hold one
--   thing. The button then says what to do first, not that it is disabled.

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local k

local function ago(days)
  return days == 0 and "today" or days == 1 and "yesterday" or `{days} days ago`
end

local function save()
  noctalia.togglePanel("hongye/desk:save")
end

local function draw()
  k:start()
  local status = noctalia.state.get("status")
  local count = status ~= nil and status.count or 0
  local first
  if status == nil or not status.linked then
    first = { id = "go", text = "Finish Setup first", enter = function()
      run.go({ "settings", "setup" })
      panel.close()
    end }
  elseif count > 0 then
    first = { id = "go", text = count == 1 and "Save 1 change first" or `Save {count} changes first`, enter = save }
  else
    first = { id = "go", text = "Update now", enter = function()
      run.go({ "save", "update" })
      save()
    end }
  end
  k:finish(ui.column({ gap = 18, paddingV = 6 }, {
    kit.head("Updates", status ~= nil and status.days ~= nil and `Your versions are from {ago(status.days)}.` or nil),
    ui.row({ paddingH = 12 }, { ui.column({ flexGrow = 1 }, { kit.well({
      ui.label({ text = "This brings new versions of every program. It can take a while, and you can keep working. If it fails, this laptop stays as it is.", fontSize = 14, maxLines = 4 }),
    }) }) }),
    k:buttons(first, { id = "close", text = "Close", enter = function()
      panel.close()
    end }),
  }), "go")
end
k = kit.new(draw)

function onOpen()
  kit.hints({ { "Tab", "Next" }, { "Enter", "Choose" }, { "Esc", "Close" } })
  run.refresh()
  draw()
end

function onClose()
  kit.hints()
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
