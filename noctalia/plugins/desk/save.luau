--!nonstrict
-- save: Win+S. The one door for everything about saving.
--
-- INTENT
-- - Whatever state the system is in, this panel shows that state and one clear
--   next step. There is no wrong moment to press Win+S.
-- - A person sees a named change in plain words, not a commit, a push and a
--   rebuild. The words Git, commit and flake do not appear here.
-- - Closing the panel never stops a save. bin/save.sh runs on by itself, and the
--   service says when it is finished.
-- - Every failure says that nothing was lost, what is wrong, and where.
--
-- The screens, first match wins:
--   running    steps, while bin/save.sh works
--   secret     a key was about to go public
--   failed     the build broke, with the file and line
--   unlinked   a fresh laptop before GitHub
--   changes    name it and save
--   other      an older version was started, or a change was tried
--   waiting    saved here, not yet sent or not running
--   saved      nothing to do

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local STEPS = {
  { "secrets", "Check for keys and tokens" },
  { "fetch", "Get what is new" },
  { "build", "Build" },
  { "send", "Send to GitHub" },
  { "switch", "Switch this laptop" },
}

local k
local seen = 0 -- `began` of a failed save the user has already dealt with
local suggested = nil

local function start(argv)
  run.save(argv)
  k.draw()
end

-- When a save was started from a panel, until bin/save.sh has reported.
local function waiting()
  return noctalia.state.get("started") or 0
end

local function open(...)
  local argv = { "settings", ... }
  return function()
    run.go(argv)
    panel.close()
  end
end

local function close()
  panel.close()
end

local function discard()
  run.json({ "save", "discard" }, function(ok, err)
    if ok == nil then
      noctalia.notifyError("Could not discard", err)
      return
    end
    noctalia.notify("Changes discarded", "They are kept aside.", {
      actions = { { id = "undo", label = "Undo" } },
      onAction = "onUndo",
    })
    run.refresh()
  end)
end

function onUndo()
  run.json({ "save", "undiscard" }, function(ok, err)
    if ok == nil then
      noctalia.notifyError("Could not bring them back", err)
    end
    run.refresh()
  end)
end

local function page(...)
  return ui.column({ gap = 18, paddingV = 6 }, kit.list(...))
end

-- ------------------------------------------------------------------ screens

local function running(progress)
  local steps, reached = {}, false
  for _, step in STEPS do
    local now = progress.step == step[1]
    reached = reached or now
    -- Steps are only ever done in this order, so all before the current are done.
    table.insert(steps, ui.row({ key = step[1], gap = 12, align = "center", minHeight = 38, paddingH = 12 }, kit.list(
      ui.box({ width = 11, height = 11, radius = 3, fill = now and "primary" or reached and "outline_variant" or kit.SAFE }),
      ui.label({
        text = step[2],
        fontSize = 14,
        fontWeight = now and "semibold" or "normal",
        color = (now or not reached) and "on_surface" or "on_surface_variant",
        flexGrow = 1,
      }),
      now and kit.text(`{math.max(0, math.floor(noctalia.nowMs() / 1000 - progress.began))} s`) or nil
    )))
  end
  return page(
    kit.head(progress.name ~= "" and progress.name or "Saving", "You can keep working. A notice tells you when it is done."),
    ui.column({ gap = 0 }, steps),
    k:buttons({ id = "hide", text = "Keep working", enter = close }, { id = "log", text = "Watch the log", enter = open("log") })
  )
end

local function where(progress)
  if progress.file == nil or progress.file == "" then
    return nil
  end
  return ui.row({ paddingH = 12 }, {
    ui.column({ flexGrow = 1 }, { kit.well({
      ui.label({ text = `{progress.file}, line {progress.line}`, fontSize = 13, fontFamily = "monospace", color = "on_surface" }),
    }) }),
  })
end

-- Opens the file, and next time Win+S shows the changes, not the old failure.
local function fix(progress, line)
  return function()
    seen = progress.began
    open("edit", progress.file, line)()
  end
end

local function failed(progress)
  local again = function()
    seen = progress.began
    k.draw()
  end
  local place = progress.file ~= nil and progress.file ~= ""
  return page(
    ui.column({ gap = 8, paddingH = 12 }, { kit.state(kit.STOP, progress.title or "Not saved"), kit.title(progress.error) }),
    where(progress),
    -- Past the build, the save exists and only the switch is missing.
    progress.step ~= "switch"
        and ui.row({ paddingH = 12 }, { kit.text("Your changes are still here. Nothing on GitHub or on this laptop was touched.") })
      or nil,
    k:buttons(
      place and {
        id = "open",
        text = (progress.line or 0) > 0 and `Open line {progress.line}` or "Open file",
        enter = fix(progress, tostring(math.max(1, progress.line or 1))),
      } or nil,
      { id = "again", text = "Back to my changes", enter = again },
      progress.state ~= "secret" and { id = "log", text = "Full log", enter = open("log") } or nil
    )
  )
end

local function changes(status)
  local count = status.count
  local save = function()
    local label = noctalia.string.trim(k.values.name or "")
    start({ "save", "run", "--name", label ~= "" and label or status.title })
  end
  local name = k:input({ id = "name", label = "Name", value = status.title, enter = save }) -- first, so Tab goes on to the files
  local rows = {}
  for _, file in status.files do
    local lines = {}
    for _, text in file.was do
      table.insert(lines, ui.label({ text = "Was  " .. text, fontSize = 13, fontFamily = "monospace", color = kit.STOP, maxLines = 1 }))
    end
    for _, text in file.now do
      table.insert(lines, ui.label({ text = "Now  " .. text, fontSize = 13, fontFamily = "monospace", color = kit.SAFE, maxLines = 1 }))
    end
    if file.more > 0 then
      table.insert(lines, kit.text(`{file.more} more lines`, { fontSize = 13 }))
    end
    -- Items only when the list scrolls, so Tab is short for a small save.
    local scrollable = #status.files > 3
    local lit = scrollable and k:add(file.file, { enter = open("edit", file.file, "1") })
    table.insert(rows, ui.column({ key = file.file, gap = 10, paddingH = 12 }, {
      kit.line(),
      ui.row({ gap = 18 }, {
        ui.row({ width = 210, gap = 8, align = "center", paddingH = 8, paddingV = 4, radius = 8, fill = lit and "surface_container_highest" or nil }, kit.list(
          scrollable and ui.box({ width = 3, height = 22, radius = 2, fill = lit and "primary" or nil }) or nil,
          ui.column({ gap = 2, flexGrow = 1 }, {
            ui.label({ text = file.area, fontSize = 14, fontWeight = lit and "semibold" or "medium", color = "on_surface" }),
            kit.text(file.file, { fontSize = 12, maxLines = 1, color = lit and "on_surface" or "on_surface_variant" }),
          })
        )),
        ui.column({ gap = 3, flexGrow = 1 }, lines),
      }),
    }))
  end
  return page(
    kit.head(count == 1 and "Save 1 change" or `Save {count} changes`),
    ui.column({ paddingH = 12 }, { name }),
    -- A tall list scrolls, so the buttons never leave the screen. The height sits on
    -- a clipping column: on the scroll itself Noctalia lets it grow with its rows.
    #rows > 3 and ui.column({ height = 270, clip = true }, { ui.scroll({ gap = 12, flexGrow = 1, revealKey = k.current }, rows) })
      or ui.column({ gap = 12 }, rows),
    k:buttons(
      { id = "save", text = "Save and apply", enter = save },
      { id = "try", text = "Try until restart", enter = function()
        start({ "save", "try" })
      end },
      false,
      { id = "discard", text = count == 1 and "Discard it" or `Discard all {count}`, danger = true, enter = discard }
    )
  )
end

local function simple(title, about, ...)
  return page(kit.head(title, about), k:buttons(...))
end

-- --------------------------------------------------------------------- choice

local function screen()
  local progress = noctalia.state.get("progress")
  local status = noctalia.state.get("status")
  if progress ~= nil and progress.state == "running" then
    noctalia.state.set("started", 0)
    return running(progress)
  end
  -- Between Enter and the first word from bin/save.sh. Four seconds, then the
  -- truth shows again even if the command never started.
  if noctalia.nowMs() - waiting() < 4000 and (progress == nil or progress.began * 1000 < waiting() - 1000) then
    return running({ name = "Saving", step = "secrets", began = noctalia.nowMs() / 1000 })
  end
  if progress ~= nil and progress.began ~= seen then
    if progress.state == "failed" or progress.state == "secret" then
      return failed(progress)
    end
  end
  if status == nil then
    return simple("Looking at your system", nil, { id = "close", text = "Close", enter = close })
  elseif not status.linked then
    return simple("Not linked to GitHub yet", "Go online and sign in. Then this laptop can save.",
      { id = "setup", text = "Open Setup", enter = open("setup") }, { id = "close", text = "Close", enter = close })
  elseif status.count > 0 then
    if status.title ~= suggested then
      suggested = status.title
      k.values.name = nil -- new changes, so the old suggestion no longer fits
    end
    return changes(status)
  elseif status.other then
    return simple("This is not your last save", "You started an older version, or tried a change. The next restart runs the last save again. If that one is broken, go back in History.",
      { id = "history", text = "History", enter = open("history") },
      { id = "again", text = "Apply the last save", enter = function()
        start({ "save", "run", "--name", "Apply the last save" })
      end },
      { id = "close", text = "Later", enter = close })
  elseif status.ahead > 0 or not status.applied then
    return simple(status.ahead > 0 and "Saved here, not on GitHub yet" or "Saved, not running yet",
      status.ahead > 0 and "It goes to GitHub when you are online." or "This laptop still runs the system from before.",
      { id = "again", text = status.ahead > 0 and "Send now" or "Apply now", enter = function()
        start({ "save", "run", "--name", "Finish the last save" })
      end }, { id = "close", text = "Later", enter = close })
  end
  return simple("Everything is saved", "Change a file or a setting, then come back.",
    { id = "history", text = "History", enter = open("history") }, { id = "files", text = "Open system files", enter = open("files") },
    status.aside and { id = "undo", text = "Bring back what you discarded", enter = onUndo } or nil)
end

local function draw()
  k:start()
  k:finish(screen())
end
k = kit.new(draw)

local isOpen = false
for _, key in { "status", "progress" } do
  noctalia.state.watch(key, function()
    if isOpen then
      draw()
    end
  end)
end

function onOpen()
  isOpen = true
  k.values.name = nil
  suggested = nil
  panel.setWantsSecondTicks(true) -- the seconds beside the current step
  run.refresh()
  draw()
end

function update()
  local progress = noctalia.state.get("progress")
  if isOpen and (waiting() > 0 or (progress ~= nil and progress.state == "running")) then
    draw()
  end
end

function onClose()
  isOpen = false
  panel.setWantsSecondTicks(false)
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
