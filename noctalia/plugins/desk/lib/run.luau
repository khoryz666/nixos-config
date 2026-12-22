--!nonstrict
-- run: call a command from bin/ and get its JSON.
--
-- INTENT
-- - Arguments go as a list, never as one string. A Wi-Fi name or a save name can
--   hold quotes, and a list cannot be misread by a shell.
-- - A failure always reaches the caller, with the command's own last line. No
--   panel may sit waiting because a command died.

local M = {}

local function lastLine(text)
  local last = ""
  for line in string.gmatch(text or "", "[^\r\n]+") do
    if noctalia.string.trim(line) ~= "" then
      last = noctalia.string.trim(line)
    end
  end
  return last
end

-- Noctalia kills a command after 5 s unless told otherwise, which cut a Wi-Fi
-- join or a Bluetooth scan short. 60 s is its most. The commands in bin/ set
-- their own shorter limits, so this is only the backstop.
local LIMIT_MS = 60000

-- done(value, error): value is the decoded JSON, or true for commands that
-- print none. On failure value is nil.
function M.json(argv, done)
  local started = noctalia.runAsync(argv, function(result)
    if result.timedOut then
      noctalia.log(`{table.concat(argv, " ", 1, math.min(#argv, 2))} took over {LIMIT_MS / 1000} s`)
      done(nil, "That took too long.")
      return
    end
    if result.exitCode ~= 0 then
      local message = lastLine(result.stderr)
      noctalia.log(`{table.concat(argv, " ", 1, math.min(#argv, 2))} failed ({result.exitCode}): {message}`)
      done(nil, message ~= "" and message or "That did not work.")
      return
    end
    if noctalia.string.trim(result.stdout) == "" then
      done(true)
      return
    end
    local value, err = noctalia.json.decode(result.stdout)
    done(value, value == nil and (err or "Unreadable answer.") or nil)
  end, LIMIT_MS)
  if not started then
    done(nil, `Could not start {argv[1]}.`)
  end
end

-- Starts something that outlives the panel, such as a build.
function M.go(argv)
  noctalia.runAsync(argv)
end

-- A secret goes through a file in the user's own runtime folder, which is in
-- memory and private. The command deletes it on first read.
function M.secret(text)
  local dir = (noctalia.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/nixos-config"
  noctalia.mkdirAll(dir)
  local path = `{dir}/secret-{math.floor(noctalia.nowMs())}`
  noctalia.writeFile(path, text) -- new files are 0600
  return path
end

function M.refresh()
  noctalia.state.set("refresh", noctalia.nowMs())
end

return M
