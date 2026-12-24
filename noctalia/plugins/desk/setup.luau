--!nonstrict
-- setup: the first minutes on a new laptop.
--
-- INTENT
-- - Someone who knows only Tab and Enter gets from the first login to a laptop
--   that can save itself, without reading a manual.
-- - One question on a screen. Only four things are asked. The rest waits on the
--   last screen, and each can be done from Settings later.
-- - The keys are learned by pressing them on real windows, not by reading. niri
--   reports what happened, so a key counts only when it worked.
-- - It opens at the first thing that is not done. Closing it halfway is fine: it
--   comes back at the next login until "Start using it".
-- - What is done is read from the system (`welcome status`), never remembered.

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local STEPS = { "Password", "Wi-Fi", "GitHub", "Five keys", "Ready" }

-- event: what niri must report for the key to count.
local LESSON = {
  { keys = "Win T", title = "Open the terminal", about = "It opens behind this box.", event = "opened" },
  { keys = "Win E", title = "Open your files", about = "New windows open on the right.", event = "opened" },
  { keys = "Win Left", title = "Go to the window on the left", about = "The lit frame moves with you.", event = "moved" },
  { keys = "Win R", title = "Change its width", about = "Press it again for the next size.", event = "sized" },
  { keys = "Win Q", title = "Close it", about = "Look at the bottom line whenever you forget a key.", event = "closed" },
}

local k
local isOpen = false
local step = 1
local done = {}
local networks = nil
local network = nil
local message = nil
local busy = false
local github = nil -- { state, code }
local lesson = 1
local subscription = nil

local go

local function read(after)
  run.json({ "welcome", "status" }, function(value)
    done = value or {}
    if after then
      after()
    end
    k.draw()
  end)
end

-- ------------------------------------------------------------------- password

local function setPassword()
  local one, two = k.values.password or "", k.values.again or ""
  if one == "" then
    message = "Type a password."
    k:focus("password")
  elseif one ~= two then
    message = "The two are not the same."
    k:focus("again")
  else
    busy, message = true, nil
    run.json({ "welcome", "password", run.secret(one) }, function(ok, err)
      busy = false
      k.values.password, k.values.again = nil, nil
      message = err
      if ok ~= nil then
        done.password = true
        go(2)
      else
        k:focus("password")
        k.draw()
      end
    end)
  end
  k.draw()
end

local function passwordStep()
  if done.password then
    return kit.head("Your password is set", "It logs you in and unlocks saved passwords."), { id = "next", text = "Next", enter = function()
      go(2)
    end }
  end
  return ui.column({ gap = 20 }, {
    kit.head("Choose a password", "It logs you in and unlocks saved passwords."),
    ui.column({ gap = 16, paddingH = 12, width = 400 }, {
      k:input({ id = "password", label = "New password", password = true }),
      k:input({ id = "again", label = "Again", password = true, enter = setPassword }),
    }),
  }), { id = "next", text = busy and "Setting" or "Set password", enter = setPassword }
end

-- ---------------------------------------------------------------------- wi-fi

local function listNetworks()
  run.json({ "welcome", "wifi-list" }, function(value)
    networks = value or {}
    if network == nil and #networks > 0 then
      network = networks[1]
    end
    k.draw()
  end)
end

local function join()
  if network == nil or busy then
    return
  end
  local argv = { "welcome", "wifi-join", network.name }
  if network.locked then
    -- Without one, NetworkManager asks Noctalia, whose own panel would close Setup.
    if (k.values.wifi or "") == "" then
      message = "Type the Wi-Fi password first."
      k:focus("wifi")
      k.draw()
      return
    end
    table.insert(argv, run.secret(k.values.wifi))
  end
  busy, message = true, nil
  k.draw()
  run.json(argv, function(ok)
    busy = false
    k.values.wifi = nil
    if ok == nil then
      message = "Could not join. Check the password."
      k:focus("wifi")
      k.rev += 1 -- a new, empty field: the old one still shows what was typed
      k.draw()
      return
    end
    read(function()
      go(3)
    end)
  end)
end

local function wifiStep()
  if done.wifi then
    return kit.head("You are online"), { id = "next", text = "Next", enter = function()
      go(3)
    end }
  end
  local rows = {}
  for i, n in networks or {} do
    table.insert(rows, k:row({
      id = "net" .. i, name = n.name, value = n.signal > 66 and "Strong" or n.signal > 33 and "Fair" or "Weak",
      chosen = network ~= nil and network.name == n.name, height = 38,
      enter = function()
        network = n
        if n.locked then
          k:focus("wifi")
          k.draw()
        else
          join()
        end
      end,
    }))
  end
  return ui.column({ gap = 16 }, kit.list(
    kit.head("Join your Wi-Fi", networks == nil and "Looking" or #rows == 0 and "Nothing found. Check the Wi-Fi switch." or "Strongest first."),
    ui.column({ gap = 2, width = 500 }, rows),
    network ~= nil and network.locked and ui.column({ paddingH = 12, width = 500 }, {
      k:input({ id = "wifi", label = `Password for {network.name}`, password = true, enter = join }),
    }) or nil
  )), { id = "next", text = busy and "Joining" or "Join", enter = join }
end

-- --------------------------------------------------------------------- github

local function signIn()
  if github ~= nil and github.state == "code" then
    noctalia.copyToClipboard(github.code, "text/plain")
    run.go({ "xdg-open", "https://github.com/login/device" })
    return
  end
  github = { state = "wait" }
  k.draw()
  noctalia.runStream("welcome github", function(text)
    local value = noctalia.json.decode(text)
    if value == nil then
      return
    end
    github = value
    if value.state == "code" then
      noctalia.copyToClipboard(value.code, "text/plain")
    elseif value.state == "done" then
      done.github = true
      run.refresh()
      go(4)
      return
    end
    k.draw()
  end)
end

local function githubStep()
  if done.github then
    return kit.head("Signed in to GitHub", "This laptop can save your system."), { id = "next", text = "Next", enter = function()
      go(4)
    end }
  end
  local state = github ~= nil and github.state or ""
  if state == "code" then
    return ui.column({ gap = 18 }, {
      kit.head("Sign in to GitHub", "Type this code in the browser. It is copied, so Ctrl V works too."),
      ui.row({ paddingH = 12 }, { ui.column({ width = 420 }, { kit.well({
        ui.label({ text = github.code, fontSize = 40, fontWeight = "medium", fontFamily = "monospace" }),
      }) }) }),
      ui.row({ paddingH = 12 }, { kit.text("This box goes on by itself once you are signed in.") }),
    }), { id = "next", text = "Open the browser", enter = signIn }
  end
  return kit.head("Sign in to GitHub", state == "failed" and "That did not finish. Try once more."
    or "Your system lives there. Signing in lets this laptop save to it."),
    { id = "next", text = state == "wait" and "Getting a code" or "Sign in", enter = signIn }
end

-- ----------------------------------------------------------------------- keys

local active = nil -- the window with the frame. The keyboard is in this box, so
-- niri's own focus event stays silent and the space's active window is used.

local known = {} -- windows seen so far. niri sends the same event for a new window
-- and for a changed title, and only a new one counts as opened.

local function onNiri(event, data)
  local new = false
  if event == "WindowsChanged" then
    known = {}
    for _, window in data.windows do
      known[window.id] = true
    end
  elseif event == "WindowOpenedOrChanged" then
    new = not known[data.window.id]
    known[data.window.id] = true
  end
  if not isOpen or step ~= 4 or lesson > #LESSON then
    return
  end
  local happened = nil
  if new then
    happened = "opened"
  elseif event == "WorkspaceActiveWindowChanged" then
    if active ~= nil and data.active_window_id ~= active then
      happened = "moved"
    end
    active = data.active_window_id
  elseif event == "WindowLayoutsChanged" then
    happened = "sized"
  elseif event == "WindowClosed" then
    happened = "closed"
  end
  if happened == LESSON[lesson].event then
    lesson += 1
    if lesson > #LESSON then
      go(5)
    else
      k.draw()
    end
  end
end

local function keysStep()
  local l = LESSON[math.min(lesson, #LESSON)]
  local caps = {}
  for key in string.gmatch(l.keys, "%S+") do
    table.insert(caps, ui.row({ paddingH = 22, minHeight = 58, minWidth = 62, radius = 10, fill = "surface_container", align = "center", justify = "center" }, {
      ui.label({ text = key, fontSize = 20, fontWeight = "medium" }),
    }))
  end
  return ui.column({ gap = 24 }, {
    ui.row({ align = "end", justify = "space_between", paddingH = 12 }, { kit.title(l.title), kit.text(`{math.min(lesson, #LESSON)} of {#LESSON}`) }),
    ui.row({ gap = 10, paddingH = 12 }, caps),
    ui.row({ paddingH = 12 }, { kit.text(l.about) }),
  }), { id = "next", text = "Skip this", enter = function()
    go(5)
  end }
end

-- ---------------------------------------------------------------------- ready

local function readyStep()
  local rows = {}
  local function add(id, name, about, isDone, shown)
    if shown ~= false then
      table.insert(rows, k:row({
        id = id, name = name, nameWidth = 120, about = about, value = isDone and "Done" or nil, dot = isDone and kit.SAFE or nil,
        enter = function()
          run.go({ "welcome", "step", id })
        end,
      }))
    end
  end
  add("fingerprint", "Fingerprint", "Unlock and approve with a touch", done.fingerprint, done.reader == true)
  add("files", "Documents", "Bring them from your other laptop", done.files)
  add("backup", "Backup", "Copy this laptop to a USB drive", done.backup)
  add("ai", "AI tools", "Sign in to opencode and Claude Code", done.ai)
  add("apps", "Apps", "Sign in to Chrome, Telegram and Discord", false)
  return ui.column({ gap = 16 }, {
    kit.head("Ready to use", "Win D opens anything. These can be done now, or later by typing setup there."),
    ui.column({ gap = 2 }, rows),
  }), { id = "next", text = "Start using it", enter = function()
    run.go({ "welcome", "finish" })
    panel.close()
  end }
end

-- ---------------------------------------------------------------------- frame

local BODY = { passwordStep, wifiStep, githubStep, keysStep, readyStep }

local function draw()
  if not isOpen then
    return
  end
  k:start()
  local body, nextButton = BODY[step]()
  local marks = {}
  local isDone = { done.password, done.wifi, done.github, lesson > #LESSON, false }
  for i, name in STEPS do
    table.insert(marks, ui.row({ key = name, gap = 12, align = "center", minHeight = 36, paddingH = 12 }, {
      ui.box({ width = 12, height = 12, radius = 3, fill = i == step and "primary" or isDone[i] and kit.SAFE or "outline_variant" }),
      ui.label({ text = name, fontSize = 14, fontWeight = i == step and "semibold" or "normal", color = i == step and "on_surface" or "on_surface_variant" }),
    }))
  end
  -- The password cannot be skipped: until it is changed, it is public.
  local canSkip = step == 2 or step == 3
  k:finish(ui.row({ gap = 28, flexGrow = 1 }, {
    ui.column({ gap = 4, width = 200 }, kit.list(
      ui.row({ paddingH = 12, paddingV = 10 }, { ui.label({ text = "Setup", fontSize = 16, fontWeight = "semibold" }) }),
      table.unpack(marks)
    )),
    ui.column({ gap = 14, flexGrow = 1, paddingV = 8 }, kit.list(
      ui.column({ flexGrow = 1 }, { body }),
      message and ui.row({ paddingH = 12 }, { kit.state(kit.STOP, message) }) or nil,
      k:buttons(
        nextButton,
        canSkip and { id = "skip", text = "Skip", enter = function()
          go(step + 1)
        end } or nil,
        false,
        step > 1 and { id = "back", text = "Back", enter = function()
          go(step - 1)
        end } or nil
      )
    )),
  }))
end
k = kit.new(draw)

go = function(target)
  step = math.clamp(target, 1, #STEPS)
  message = nil
  busy = false
  k.current = nil
  if step == 2 and not done.wifi then
    listNetworks()
  elseif step == 3 and not done.wifi and not done.github then
    message = "GitHub needs the internet. Join a Wi-Fi first."
  elseif step == 4 then
    lesson = 1
  end
  k:focus(nil)
  draw()
  if step >= 3 then
    k:focus("next") -- the obvious next thing, not the first row of extras
    draw()
  end
end

function onOpen()
  isOpen = true
  kit.hints({ { "Tab", "Next" }, { "Shift Tab", "Previous" }, { "Enter", "Choose" }, { "Esc", "Finish later" } })
  if subscription == nil then
    subscription = noctalia.compositor.subscribe(nil, onNiri)
  end
  draw()
  read(function()
    go(not done.password and 1 or not done.wifi and 2 or not done.github and 3 or lesson <= #LESSON and 4 or 5)
  end)
end

function onClose()
  isOpen = false
  if subscription ~= nil then
    noctalia.compositor.unsubscribe(subscription)
    subscription = nil
  end
  k.values = {} -- no password stays in memory
  kit.hints()
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
