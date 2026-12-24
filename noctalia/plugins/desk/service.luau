--!nonstrict
-- service: watches the system and publishes what it sees. No drawing.
--
-- INTENT
-- - One watcher, many readers. The bar, the key line and the panels only read
--   noctalia.state, so they can never disagree with each other.
-- - Speak only when the user can act: a save finished or failed, the other
--   laptop saved something, an update is due. Each is said once, and the bar
--   keeps showing it after the notice is gone.
-- - Cheap: a small file read every two seconds, `git status` every ten.
--
-- STATE it publishes
--   status    `save status`, see bin/save.sh
--   progress  the running or last save, see write_progress in bin/save.sh
--   focus     { app, title, windows, overview } from niri
--   online    false when there is no network
-- STATE it reads
--   refresh   set by a panel after a change, to look again now

local run = require("./lib/run.luau")

local progressPath = (noctalia.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nixos-config/save.json"

local ticks = 0
local lastProgress = nil
local toldBehind = 0
local toldUpdate = false

-- ------------------------------------------------------------------- the repo

local function readStatus()
  run.json({ "save", "status" }, function(status)
    if status == nil then
      return -- git is busy, for example during a save. The next look will do.
    end
    noctalia.state.set("status", status)

    local behind = #status.behind
    if behind > 0 and behind ~= toldBehind then
      noctalia.notify(
        behind == 1 and "1 save from your other laptop" or `{behind} saves from your other laptop`,
        table.concat(status.behind, ". ", 1, math.min(behind, 3)) .. ".",
        { actions = { { id = "open", label = "See them" } }, onAction = "onNotice", context = "save" }
      )
    end
    toldBehind = behind

    -- A week, because browser and kernel fixes arrive only with an update.
    if (status.days or 0) >= 7 and not toldUpdate then
      toldUpdate = true
      noctalia.notify("Update is due", `Your versions are {status.days} days old. Security fixes only arrive with an update.`, {
        actions = { { id = "open", label = "Update" } },
        onAction = "onNotice",
        context = "updates",
      })
    end
  end)
end

local function readOnline()
  run.json({ "sh", "-c", 'nmcli -t networking connectivity | grep -qx full && echo true || echo false' }, function(value)
    noctalia.state.set("online", value ~= false)
  end)
end

-- Learns what the other laptops saved. Offline it fails quietly.
local function fetch()
  run.json({ "save", "fetch" }, function()
    readStatus()
  end)
end

local function readProgress()
  local raw = noctalia.readFile(progressPath)
  if raw == nil or raw == lastProgress then
    return
  end
  local first = lastProgress == nil
  lastProgress = raw
  local progress = noctalia.json.decode(raw)
  if progress == nil then
    return
  end
  noctalia.state.set("progress", progress)
  if first then
    return -- a save from before Noctalia started is not news
  end
  if progress.state == "done" then
    noctalia.notify(progress.name, progress.pending and "Saved on this laptop. It goes to GitHub when you are online." or "Saved and running.")
    readStatus()
  elseif progress.state == "tried" then
    noctalia.notify("Running until you restart", "It is not saved yet. Press Win S to keep it.")
    readStatus()
  elseif progress.state ~= "running" then
    noctalia.notifyError(progress.title or "Not saved", progress.error, {
      actions = { { id = "open", label = "See why" } },
      onAction = "onNotice",
      context = "save",
    })
    readStatus()
  end
end

function onNotice(_, panelId)
  noctalia.togglePanel("hongye/desk:" .. panelId)
end

-- --------------------------------------------------------------- the windows

local windows = {} -- id -> window
local focused = nil
local overview = false
local activeSpace = nil

local function publishFocus()
  local count = 0
  for _, window in windows do
    if window.workspace_id == activeSpace then
      count += 1
    end
  end
  local window = focused and windows[focused] or nil
  noctalia.state.set("focus", {
    app = window and window.app_id or "",
    title = window and window.title or "",
    windows = count,
    overview = overview,
  })
end

local function onNiri(event, data)
  if event == "reset" then
    windows, focused, overview, activeSpace = {}, nil, false, nil
  elseif event == "WindowsChanged" then
    windows, focused = {}, nil
    for _, window in data.windows do
      windows[window.id] = window
      if window.is_focused then
        focused = window.id
      end
    end
  elseif event == "WindowOpenedOrChanged" then
    windows[data.window.id] = data.window
    if data.window.is_focused then
      focused = data.window.id
    end
  elseif event == "WindowClosed" then
    windows[data.id] = nil
    if focused == data.id then
      focused = nil
    end
  elseif event == "WindowFocusChanged" then
    -- nil while a panel such as Open holds the keyboard. The key line uses that.
    focused = data.id
  elseif event == "OverviewOpenedOrClosed" then
    overview = data.is_open
  elseif event == "WorkspacesChanged" then
    for _, space in data.workspaces do
      if space.is_focused then
        activeSpace = space.id
      end
    end
  elseif event == "WorkspaceActivated" then
    if data.focused then
      activeSpace = data.id
    end
  else
    return
  end
  publishFocus()
end

-- -------------------------------------------------------------------- running

noctalia.state.set("hints", {})
noctalia.state.watch("refresh", function()
  readStatus()
end)
if noctalia.compositor.subscribe(nil, onNiri) == nil then
  noctalia.log("no niri event stream, so the key line shows only its default keys")
end

noctalia.setUpdateInterval(2000)
function update()
  readProgress()
  if ticks % 5 == 0 then
    readStatus()
    readOnline()
  end
  if ticks % 900 == 5 then -- after ten seconds, then every half hour
    fetch()
    run.go({ "add-program", "index" }) -- does nothing when it is up to date
  end
  ticks += 1
end

function onResume()
  ticks = 5 -- a lid opened after a night: ask GitHub soon
end
