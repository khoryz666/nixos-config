--!nonstrict
-- kit: rows, buttons, fields and the focus that moves between them.
--
-- INTENT
-- - One lit thing. Exactly one item on a panel is filled with "primary", and it
--   is the one Enter acts on. Never use "primary" as decoration.
-- - Tab, Shift+Tab, Up and Down walk every item in reading order. Left and Right
--   do the same unless a panel gives them a meaning (Settings has two columns).
--   Someone who knows only Tab and Enter can use everything.
-- - The panel owns the focus, not Noctalia. The keys are captured in plugin.toml
--   and arrive in onKey. Noctalia's own focus would light a second item.
-- - Esc is Noctalia's and always closes. Do not try to catch it.
--
-- USE
--   local k = kit.new(draw)              one for each panel
--   function onKey(chord, pressed) k:key(chord, pressed) end
--   in draw: k:start(), build with k:row / k:button / k:input, then k:finish(tree)

local M = {}

-- Colours with one meaning each, matched to palettes/Hongye.json so semantic
-- status stays consistent across panels, bar, terminal and editors.
-- Looked up at each draw, so do not keep them in a variable.
local NIGHT = {
  SAFE = "#7cb593", -- saved, connected, done
  WAIT = "#ddb065", -- not saved yet, due, busy
  STOP = "error", -- failed, erase, discard
}
local DAY = { SAFE = "#286b49", WAIT = "#8f5700", STOP = "#b42b3e" }
setmetatable(M, {
  __index = function(_, name)
    return (noctalia.isDarkMode() and NIGHT or DAY)[name]
  end,
})

-- A nil in the middle of a list would cut off what follows it.
function M.list(...)
  local out = {}
  for i = 1, select("#", ...) do
    local node = (select(i, ...))
    if node then
      table.insert(out, node)
    end
  end
  return out
end

function M.title(text)
  return ui.label({ text = text, fontSize = 22, fontWeight = "semibold" })
end

function M.text(text, props)
  local p = { text = text, fontSize = 14, color = "on_surface_variant" }
  for key, value in props or {} do
    p[key] = value
  end
  return ui.label(p)
end

function M.head(title, about)
  return ui.column({ gap = 6, paddingH = 12 }, M.list(M.title(title), about and M.text(about, { maxLines = 3 }) or nil))
end

-- A square and a word. Colour is never alone, for anyone who cannot tell the
-- colours apart.
function M.state(color, text, ink, size)
  local box = (size or 14) <= 13 and 8 or 9
  return ui.row({ gap = 8, align = "center" }, {
    ui.box({ width = box, height = box, radius = 2, fill = color }),
    ui.label({ text = text, fontSize = size or 14, color = ink or "on_surface" }),
  })
end

-- Key caps. "Win Shift S" gives three caps. Keys are words, never arrows or signs.
-- On a focused row (lit), step down to surface_container so caps stay distinct.
function M.caps(keys, lit)
  local fill = lit and "surface_container" or "surface_container_highest"
  local caps = {}
  for key in string.gmatch(keys, "%S+") do
    table.insert(caps, ui.row({ paddingH = 7, paddingV = 3, radius = 5, fill = fill, align = "center" }, {
      ui.label({ text = key, fontSize = 12, fontWeight = "medium", fontFamily = "monospace", color = "on_surface" }),
    }))
  end
  return ui.row({ gap = 5, align = "center" }, caps)
end

function M.well(children)
  return ui.column({ fill = "surface_container", radius = 10, padding = 16, gap = 4 }, children)
end

function M.line()
  return ui.separator({ thickness = 1, color = "outline_variant", orientation = "horizontal" })
end

local Kit = {}
Kit.__index = Kit

function M.new(draw)
  return setmetatable({ draw = draw, items = {}, current = nil, values = {}, rev = 0 }, Kit)
end

function Kit:start()
  self.items = {}
end

function Kit:add(id, item)
  item.id = id
  table.insert(self.items, item)
  return self.current == id
end

function Kit:index()
  for i, item in self.items do
    if item.id == self.current then
      return i
    end
  end
  return nil
end

-- Draws the tree. If the focused item is gone (a row was removed, a step
-- changed), the focus goes to `first`, or to the first item, and it draws again.
function Kit:finish(tree, first)
  if #self.items > 0 and not self:index() then
    self.current = first or self.items[1].id
    if not self:index() then
      self.current = self.items[1].id
    end
    self.rev += 1
    self.draw()
    return
  end
  panel.render(tree)
end

function Kit:focus(id)
  if self.current ~= id then
    self.current = id
    self.rev += 1 -- a field takes the keyboard only when it is created anew
  end
end

function Kit:move(step)
  local count = #self.items
  if count == 0 then
    return
  end
  local i = (self:index() or 1) + step
  -- Wraps, so Tab never gets stuck at the end.
  self:focus(self.items[(i - 1) % count + 1].id)
  self.draw()
end

-- Returns true when the key was used.
function Kit:key(chord, pressed)
  if not pressed then
    return false
  end
  local i = self:index()
  local item = i and self.items[i] or nil
  -- A captured chord never reaches a text field (Noctalia gives it only printable
  -- keys), so Left, Right and Del must not jump out of a field mid-word.
  -- shortcut: the cursor cannot move inside a field; Backspace still edits. Upgrade
  -- if Noctalia ever lets a focused field keep the chords a panel captures.
  if item and item.field and (chord == "left" or chord == "right" or chord == "del") then
    return true
  end
  if chord == "return" then
    if item and item.enter then
      item.enter()
    end
  elseif chord == "del" then
    if item and item.delete then
      item.delete()
    end
  elseif chord == "down" or chord == "right" or chord == "tab" then
    self:move(1)
  elseif chord == "up" or chord == "left" or chord == "shift+tab" or chord == "shift+iso_left_tab" then
    self:move(-1)
  else
    return false
  end
  return true
end

-- The pointer still works: a click focuses the item and does the same as Enter.
function Kit:click(id, enter)
  return function()
    self:focus(id)
    if enter then
      enter()
    else
      self.draw()
    end
  end
end

-- row{ id, name, about, value, nameWidth, height, dot, enter, delete, chosen }
-- chosen marks the open group or the picked option while the focus is elsewhere.
function Kit:row(r)
  local lit = self:add(r.id, { enter = r.enter, delete = r.delete })
  local quiet = lit and "on_surface" or "on_surface_variant"
  return ui.row({
    key = "row-" .. r.id,
    gap = 10,
    align = "center",
    paddingH = 12,
    minHeight = r.height or 42,
    radius = 8,
    fill = lit and "surface_container_highest" or r.chosen and "surface_container" or nil,
    onClick = self:click(r.id, r.enter),
  }, M.list(
    ui.box({ width = 3, height = lit and 18 or 14, radius = 2, fill = lit and "primary" or r.chosen and "outline" or nil }),
    ui.label({
      text = r.name,
      fontSize = 14,
      fontWeight = (lit or r.chosen) and "semibold" or "medium",
      color = "on_surface",
      maxLines = 1,
      width = r.nameWidth,
      flexGrow = r.about == nil and r.nameWidth == nil and 1 or 0,
    }),
    (r.about ~= nil or r.nameWidth ~= nil)
        and ui.label({ text = r.about or "", fontSize = 14, color = quiet, maxLines = 1, flexGrow = 1 })
      or nil,
    r.dot and ui.box({ width = 9, height = 9, radius = 2, fill = r.dot }) or nil,
    r.value and r.value ~= "" and ui.label({ text = r.value, fontSize = 14, color = quiet, maxLines = 1 }) or nil
  ))
end

-- button{ id, text, enter, danger }
function Kit:button(b)
  local lit = self:add(b.id, { enter = b.enter })
  local fill = lit and (b.danger and "error" or "primary") or "surface_container"
  local ink = lit and (b.danger and "on_error" or "on_primary") or (b.danger and M.STOP or "on_surface")
  return ui.row({
    key = "button-" .. b.id,
    align = "center",
    justify = "center",
    paddingH = 18,
    minHeight = 40,
    radius = 8,
    fill = fill,
    onClick = self:click(b.id, b.enter),
  }, {
    ui.label({
      text = b.text,
      fontSize = 14,
      fontWeight = "medium",
      color = ink,
    }),
  })
end

-- Buttons in a line. A `false` entry pushes the rest to the right side.
function Kit:buttons(...)
  local out = {}
  for i = 1, select("#", ...) do
    local b = (select(i, ...))
    if b == false then
      table.insert(out, ui.spacer({ flexGrow = 1 }))
    elseif b then
      table.insert(out, self:button(b))
    end
  end
  return ui.row({ gap = 10, align = "center", paddingH = 12 }, out)
end

-- input{ id, label, value, placeholder, password, enter, change }
-- The host owns the text while it is typed, so it is kept in self.values and
-- given back whenever the field is made again. Enter goes to `enter`, or on to
-- the next item, which is what a form wants.
function Kit:input(f)
  local enter = f.enter or function()
    self:move(1)
  end
  local lit = self:add(f.id, { enter = enter, field = true })
  if self.values[f.id] == nil then
    self.values[f.id] = f.value or ""
  end
  return ui.column({ key = "field-" .. f.id, gap = 6 }, M.list(
    f.label and M.text(f.label, { color = "on_surface" }) or nil,
    ui.input({
      key = f.id .. (lit and "-on-" .. self.rev or "-off"),
      value = self.values[f.id],
      placeholder = f.placeholder or "",
      password = f.password or false,
      controlSize = "lg",
      focus = lit,
      onChange = function(text)
        self.values[f.id] = text
        if f.change then
          f.change(text)
        end
      end,
    })
  ))
end

return M
