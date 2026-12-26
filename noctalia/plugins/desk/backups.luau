--!nonstrict
-- backups: two copies of the user's files, one of the phone, and getting a file back.
--
-- INTENT
-- - Each copy is named by where it is, with the accident it helps with. "Snapshot"
--   and "restic" tell a person nothing at the moment a file is gone.
-- - Only the USB drive survives losing the laptop. If it is old, it says so.
-- - Restoring never replaces: the present file is kept beside it.

local kit = require("./lib/kit.luau")
local run = require("./lib/run.luau")

local k
local view = "copies"
local data = nil
local copies = nil
local message = nil
local chosen = 1

local function doing(...)
  local argv = { "settings", ... }
  return function()
    run.go(argv)
    panel.close()
  end
end

local function show(name)
  return function()
    view = name
    copies, message = nil, nil
    k.current = nil
    k.draw()
  end
end

local function line(where, state, why, button, color)
  return ui.column({ gap = 12, paddingH = 12 }, {
    kit.line(),
    ui.row({ gap = 18, align = "center" }, {
      ui.label({ text = where, fontSize = 14, fontWeight = "medium", width = 150 }),
      ui.column({ gap = 2, flexGrow = 1 }, { ui.label({ text = state, fontSize = 14, color = color }), kit.text(why) }),
      k:button(button),
    }),
  })
end

local function copiesView()
  local d = data or { snapshot = "", usb = "", days = 0, phone = "", phoneDays = 0 }
  local old = (d.days or 0) >= 14
  local phoneOld = (d.phoneDays or 0) >= 14
  return ui.column({ gap = 14, paddingV = 6 }, {
    kit.head("Backups"),
    line("On this laptop", d.snapshot ~= "" and `Every hour, last {d.snapshot}` or "Every hour", "For a file you deleted or broke",
      { id = "restore", text = "Restore a file", enter = show("restore") }),
    line("On the USB drive", d.usb == "" and "Never" or old and `Old, {d.days} days ago` or `Last {d.usb}`, "For a laptop lost or stolen",
      { id = "usb", text = d.usb ~= "" and "Back up now" or "Set up", enter = doing("backup") }, old and kit.WAIT or nil),
    line("Your phone", d.phone == "" and "Never" or phoneOld and `Old, {d.phoneDays} days ago` or `Last {d.phone}`, "On its own USB drive, for a phone lost or broken",
      { id = "phone", text = d.phone ~= "" and "Back up now" or "Set up", enter = doing("phone-backup") }, phoneOld and kit.WAIT or nil),
  })
end

local function find()
  message = "Looking"
  copies = nil
  run.json({ "restore", "list", k.values.file }, function(value, err)
    copies = value or {}
    message = err or #copies == 0 and "No earlier copies of a file with this name. For a folder, or a name you forgot, browse the copies." or nil
    chosen = 1
    if #copies > 0 then
      k:focus("copy1")
    end
    k.draw()
  end)
  k.draw()
end

local function put()
  run.json({ "restore", "put", copies[chosen].copy, k.values.file }, function(ok, err)
    if ok == nil then
      message = err
      k.draw()
      return
    end
    noctalia.notify("File restored", "The one you had is kept beside it.")
    panel.close()
  end)
end

local function browse()
  run.json({ "restore", "folder", k.values.file }, function(value, err)
    if value == nil then
      message = err
      k.draw()
      return
    end
    noctalia.openPath(value.folder)
    noctalia.notify("The newest copies are open in Files", "Copy what you need into your own folder.")
    panel.close()
  end)
end

local function restoreView()
  local rows = {}
  for i, copy in copies or {} do
    table.insert(rows, k:row({
      id = "copy" .. i, name = copy.when, value = `{math.ceil(copy.size / 1024)} kB`, chosen = i == chosen,
      enter = function()
        chosen = i
        k:focus("put")
        k.draw()
      end,
    }))
  end
  return ui.column({ gap = 18, paddingV = 6 }, kit.list(
    kit.head("Restore a file"),
    ui.column({ paddingH = 12 }, { k:input({ id = "file", label = "File", value = "~/Documents/", enter = find }) }),
    message and ui.row({ paddingH = 12 }, { kit.text(message, { maxLines = 2 }) }) or nil,
    #rows > 0 and ui.column({ gap = 2 }, rows) or nil,
    k:buttons(
      #rows > 0 and { id = "put", text = `Put back {copies[chosen].when}`, enter = put } or nil,
      #rows > 0 and { id = "open", text = "Open to check", enter = function()
        noctalia.openPath(copies[chosen].copy)
      end } or nil,
      { id = "browse", text = "Browse the copies", enter = browse }
    ),
    ui.row({ paddingH = 12 }, { kit.text("The file you have now is kept beside it.") })
  ))
end

local function draw()
  k:start()
  k:finish(view == "restore" and restoreView() or copiesView())
end
k = kit.new(draw)

function onOpen(context)
  k.values = {}
  show(context == "restore" and "restore" or "copies")()
  run.json({ "restore", "status" }, function(value)
    data = value
    draw()
  end)
end

function onKey(chord, pressed)
  k:key(chord, pressed)
end
