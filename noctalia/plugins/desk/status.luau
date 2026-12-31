--!nonstrict
-- status: one or two short words at the right of the top bar.
--
-- INTENT
-- - The bar speaks about saving because that is the promise of this system: what
--   runs here is what is on GitHub. "Saved" means exactly that.
-- - Only the most important state shows, worst first. Anything else is noise.
-- - Win+S opens the panel for whatever this says. A click does the same.

local kit = require("./lib/kit.luau")

local function choose()
  local progress = noctalia.state.get("progress")
  if progress ~= nil and progress.state == "running" then
    return "primary", progress.step == "switch" and "Switching" or "Saving"
  end
  local status = noctalia.state.get("status")
  if status == nil then
    return nil
  end
  if not status.linked then
    return kit.WAIT, "Not linked"
  end
  local changes = status.count or 0
  if changes > 0 then
    return kit.WAIT, `{changes} unsaved`
  end
  if status.other then
    return kit.WAIT, "Not your last save"
  end
  if status.ahead > 0 then
    return kit.WAIT, `{status.ahead} to send`
  end
  if not status.applied then
    return kit.WAIT, "Not applied"
  end
  return kit.SAFE, ""
end

local function draw()
  local color, text = choose()
  local mark = nil
  if color then
    mark = text ~= "" and kit.state(color, text, nil, 13)
      or ui.box({ width = 7, height = 7, radius = 2, fill = color })
  end
  barWidget.render(ui.row({ gap = 14, align = "center" }, kit.list(
    noctalia.state.get("focus") == true and kit.state("primary", "Focus", nil, 13) or nil,
    noctalia.state.get("online") == false and kit.state(kit.WAIT, "No Wi-Fi", nil, 13) or nil,
    mark
  )))
end

for _, key in { "status", "progress", "online", "focus", "dark" } do
  noctalia.state.watch(key, draw)
end
draw()

function onClick()
  noctalia.togglePanel("hongye/desk:save")
end
