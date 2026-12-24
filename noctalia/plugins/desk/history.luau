--!nonstrict
-- history: every save, and which one is running.
--
-- INTENT
-- - Going back adds a save. The confirm screen says so, because a person will
--   hesitate to press a button that sounds like losing work.

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local k
local history = nil
local problem = nil
local chosen = nil -- the save being acted on
local confirm = false

local function ask(save)
  return function()
    chosen = save
    confirm = true
    k:focus("back")
    k.draw()
  end
end

local function confirmPage()
  local undone, rows = {}, {}
  for _, save in history.saves do
    if save.rev == chosen.rev then
      break
    end
    table.insert(undone, save)
  end
  -- A long list scrolls, so its rows are items that Up and Down reach.
  for i, save in undone do
    if #undone > 8 then
      rows[i] = k:row({ id = "undo-" .. save.rev, name = save.name, enter = function()
        run.go({ "settings", "diff", save.rev })
        panel.close()
      end })
    else
      rows[i] = ui.label({ text = save.name, fontSize = 14, maxLines = 1 })
    end
  end
  local status = noctalia.state.get("status")
  local unsaved = status ~= nil and (status.count or 0) > 0
  if #undone == 0 then
    return ui.column({ gap = 18 }, {
      kit.head(chosen.name, "This is your newest save."),
      k:buttons({ id = "back", text = "See changes", enter = function()
        run.go({ "settings", "diff", chosen.rev })
        panel.close()
      end }, { id = "cancel", text = "Close", enter = function()
        confirm = false
        k:focus(chosen.rev)
        k.draw()
      end }),
    })
  end
  return ui.column({ gap = 18 }, {
    kit.head(`Go back to {chosen.name}?`, "This makes a new save that undoes these. They stay in History."),
    ui.row({ paddingH = 12 }, { ui.column({ flexGrow = 1 }, { #undone > 8 and ui.column({ height = 220, clip = true }, { ui.scroll({ gap = 4, flexGrow = 1, revealKey = "row-" .. (k.current or "") }, rows) }) or kit.well(rows) }) }),
    k:buttons(
      unsaved and { id = "back", text = "Save your changes first", enter = function()
        noctalia.togglePanel("hongye/desk:save")
      end } or { id = "back", text = "Go back", enter = function()
        run.save({ "save", "back", chosen.rev })
        noctalia.togglePanel("hongye/desk:save") -- shows the steps
      end },
      { id = "diff", text = "See changes", enter = function()
        run.go({ "settings", "diff", chosen.rev })
        panel.close()
      end },
      { id = "cancel", text = "Cancel", enter = function()
        confirm = false
        k:focus(chosen.rev)
        k.draw()
      end }
    ),
  })
end

local function draw()
  k:start()
  if history == nil then
    k:finish(ui.column({ gap = 18 }, { kit.head("History", problem or "Reading your saves") }))
    return
  end
  if confirm then
    k:finish(confirmPage(), "back")
    return
  end
  local rows = {}
  for _, save in history.saves do
    local lit = k:add(save.rev, { enter = ask(save) })
    table.insert(rows, ui.row({
      key = save.rev, gap = 16, align = "center", paddingH = 12, minHeight = 50, radius = 8,
      fill = lit and "primary" or nil, onClick = k:click(save.rev, ask(save)),
    }, kit.list(
      ui.label({ text = save.when, fontSize = 14, width = 92, color = lit and "on_primary/0.8" or "on_surface_variant" }),
      ui.label({ text = save.name, fontSize = 14, fontWeight = "medium", maxLines = 1, flexGrow = 1, color = lit and "on_primary" or "on_surface" }),
      save.running and ui.label({ text = "Running now", fontSize = 13, color = lit and "on_primary" or kit.SAFE }) or nil
    )))
  end
  k:finish(ui.column({ gap = 14, flexGrow = 1 }, {
    ui.row({ paddingH = 12 }, { kit.title("History") }),
    ui.scroll({ gap = 2, flexGrow = 1, revealKey = k.current }, rows),
  }))
end
k = kit.new(draw)

function onOpen()
  confirm = false
  history = nil
  problem = nil
  kit.hints({ { "Up Down", "Move" }, { "Enter", "Go back or see changes" }, { "Esc", "Close" } })
  draw()
  run.json({ "save", "history" }, function(value, err)
    history, problem = value, err
    draw()
  end)
end

function onClose()
  kit.hints()
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
