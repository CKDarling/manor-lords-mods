-- RetinueStyler loader. Registers console commands once and forwards them to
-- retinue.lua, which holds all the real code. rs_reload re-reads retinue.lua
-- in place, so we can iterate without UE4SS's hot-reload (which reloads every
-- mod and crashes the game with C++ mods installed).
--
-- Console (~):
--   rs <command> [args]      run a player command (impl.PLAYER_COMMANDS)
--   rs / rs help             list the player commands
--
-- Developer mode (a dev.txt file in the mod folder; never shipped) adds:
--   rs_ping                  mod status and version
--   rs_reload                reload retinue.lua (a failed reload keeps the old code)
--   rs_find <text>           search game classes/functions by name
--   rs_inspect               with the retinue editor open: log every soldier's look
--   rs <any function>        any command in retinue.lua: snap, diff, new ones
--
-- Hotkeys (with the retinue editor open):
--   Ctrl+Shift+C             rs copy_unit
--   Ctrl+Shift+Z             rs undo

local MOD = "[RetinueStyler]"
local DIR = debug.getinfo(1, "S").source:sub(2):match("^(.*[\\/])") or ""

local DEV = false
do
    local f = io.open(DIR .. "..\\dev.txt", "r") or io.open(DIR .. "../dev.txt", "r")
    if f then f:close(); DEV = true end
end

local impl = nil

local function log(msg)
    print(MOD .. " " .. tostring(msg) .. "\n")
end

-- Returns a function that writes to the UE4SS log and the in-game console.
local function sayer(ar)
    return function(msg)
        log(msg)
        if ar then pcall(function() ar:Log(MOD .. " " .. tostring(msg)) end) end
    end
end

-- Load retinue.lua. On any failure, keep the previously loaded version.
local function loadImpl()
    local chunk, err = loadfile(DIR .. "retinue.lua")
    if not chunk then return false, "syntax error: " .. tostring(err) end
    local ok, mod = pcall(chunk)
    if not ok then return false, "error while loading: " .. tostring(mod) end
    if type(mod) ~= "table" then return false, "retinue.lua must return a table" end
    impl = mod
    return true
end

local function run(name, fnName, params, ar)
    local say = sayer(ar)
    if not impl then
        say(name .. ": code not loaded; fix retinue.lua and run rs_reload")
    elseif type(impl[fnName]) ~= "function" then
        say(name .. ": unknown command '" .. tostring(fnName) .. "'")
    else
        local ok, err = pcall(impl[fnName], params or {}, say)
        if not ok then say(name .. " failed: " .. tostring(err)) end
    end
    return true
end

do
    local ok, err = loadImpl()
    if ok then
        log("Loaded v" .. tostring(impl.VERSION) .. (DEV and " (developer mode)" or ""))
    else
        log("FAILED to load retinue.lua: " .. err)
    end
end

-- Players can only reach the commands retinue.lua lists as player commands.
local function allowed(fnName)
    if DEV then return true end
    local list = impl and impl.PLAYER_COMMANDS
    return type(list) == "table" and list[fnName] == true
end

-- rs <command> [args]: forwards to retinue.lua's function of that name.
-- A bare "rs" shows the help.
RegisterConsoleCommandHandler("rs", function(_, params, ar)
    params = params or {}
    local sub = params[1]
    if not sub then
        return run("rs", "help", {}, ar)
    end
    if not allowed(sub) then
        sayer(ar)("rs: unknown command '" .. tostring(sub) .. "'. Type rs for the list.")
        return true
    end
    local rest = {}
    for i = 2, #params do rest[#rest + 1] = params[i] end
    return run("rs " .. sub, sub, rest, ar)
end)

if DEV then

RegisterConsoleCommandHandler("rs_ping", function(_, _, ar)
    local say = sayer(ar)
    if impl then
        say("pong v" .. tostring(impl.VERSION))
    else
        say("pong (retinue.lua not loaded; see UE4SS.log)")
    end
    return true
end)

RegisterConsoleCommandHandler("rs_reload", function(_, _, ar)
    local say = sayer(ar)
    local ok, err = loadImpl()
    if ok then
        say("reloaded v" .. tostring(impl.VERSION))
    else
        say("reload FAILED, still running the previous version: " .. err)
    end
    return true
end)

RegisterConsoleCommandHandler("rs_find", function(_, params, ar)
    return run("rs_find", "find", params, ar)
end)

RegisterConsoleCommandHandler("rs_inspect", function(_, params, ar)
    return run("rs_inspect", "inspect", params, ar)
end)

end -- DEV

-- Hotkeys. Keybind callbacks fire outside the game thread, and touching game
-- objects from there can crash, so the work is handed to the game thread.
-- Results go to UE4SS.log (there is no console to print to); the knights
-- changing on screen is the feedback.
local function onGameThread(fn)
    if type(ExecuteInGameThread) == "function" then
        ExecuteInGameThread(fn)
    else
        fn()
    end
end

local function hotkey(key, fnName)
    local ok, err = pcall(function()
        RegisterKeyBind(key, { ModifierKey.CONTROL, ModifierKey.SHIFT }, function()
            onGameThread(function() run("hotkey " .. fnName, fnName, {}, nil) end)
        end)
    end)
    if not ok then log("could not register hotkey for " .. fnName .. ": " .. tostring(err)) end
end

hotkey(Key.C, "copy_unit")
hotkey(Key.Z, "undo")
