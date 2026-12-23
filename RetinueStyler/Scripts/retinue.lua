-- RetinueStyler implementation. Loaded by main.lua, and reloaded in place by
-- the rs_reload console command. This file must not register hooks, keybinds
-- or console commands itself: it returns a table of command functions.
--
-- Each command receives (params, say) where say(msg) writes to the UE4SS log
-- and the in-game console.

local M = {}
M.VERSION = "1.0.0"

local MOD = "[RetinueStyler]"

local function log(msg)
    print(MOD .. " " .. tostring(msg) .. "\n")
end

-- Run fn, returning its value or nil if it fails (game objects can vanish).
local function try(fn)
    local ok, v = pcall(fn)
    if ok then return v end
    return nil
end

---------------------------------------------------------------------------
-- rs_find <text>
---------------------------------------------------------------------------

local TYPES = {
    Class = true,
    BlueprintGeneratedClass = true,
    WidgetBlueprintGeneratedClass = true,
    ScriptStruct = true,
    UserDefinedStruct = true,
    Enum = true,
    UserDefinedEnum = true,
    Function = true,
}

local MAX_HITS = 500

function M.find(params, say)
    local needle = table.concat(params or {}, " "):lower()
    if needle == "" then needle = "retinue" end

    local hits = 0
    ForEachUObject(function(obj)
        if hits >= MAX_HITS then return end
        local t = try(function() return obj:GetClass():GetFName():ToString() end)
        if t and TYPES[t] then
            local full = try(function() return obj:GetFullName() end)
            if full and full:lower():find(needle, 1, true) then
                hits = hits + 1
                log("FIND " .. full)
            end
        end
    end)

    say(string.format("rs_find '%s': %d hits%s (details in UE4SS.log)",
        needle, hits, hits >= MAX_HITS and " (capped)" or ""))
end

---------------------------------------------------------------------------
-- rs_inspect: read-only dump of the retinue shown in the open editor
---------------------------------------------------------------------------

-- EEquipmentSlot values from the game (ManorLords_enums.hpp).
local SLOT_NAMES = {
    [0] = "Body", [1] = "Weapon", [2] = "Shield", [3] = "Helmet",
    [4] = "Accessory", [5] = "Bonus", [6] = "Head",
}

local function slotName(k)
    return SLOT_NAMES[k] or ("slot" .. tostring(k))
end

local function num(v)
    if type(v) == "number" then
        if v == math.floor(v) then return tostring(math.floor(v)) end
        return string.format("%.3f", v)
    end
    return tostring(v)
end

-- Read a TMap<EEquipmentSlot, X> into "{Slot=value ...}" sorted by slot.
-- fmt turns the map value into text.
local function mapToText(map, fmt)
    local parts = {}
    local ok = pcall(function()
        map:ForEach(function(key, value)
            local k = key:get()
            local v = value:get()
            parts[#parts + 1] = { k = k, text = slotName(k) .. "=" .. fmt(v) }
        end)
    end)
    if not ok then return "<unreadable>" end
    table.sort(parts, function(a, b) return a.k < b.k end)
    local out = {}
    for _, p in ipairs(parts) do out[#out + 1] = p.text end
    return "{" .. table.concat(out, " ") .. "}"
end

local function vecText(v)
    local x = try(function() return v.X end)
    local y = try(function() return v.Y end)
    local z = try(function() return v.Z end)
    return "(" .. num(x) .. "," .. num(y) .. "," .. num(z) .. ")"
end

local function equipmentText(e)
    local f = function(name) return num(try(function() return e[name] end)) end
    return string.format("body=%s head=%s wpn=%s shield=%s coif=%s helmet=%s bonus=%s",
        f("bodyType"), f("headType"), f("wpnType"), f("shieldType"),
        f("coifType"), f("helmetType"), f("bonusType"))
end

local function unitName(u)
    return try(function() return u:GetFName():ToString() end) or "?"
end

local function retinueCount(w)
    return try(function() return w.retinue:GetArrayNum() end)
        or try(function() return #w.retinue end)
        or 0
end

-- The game can hold several retinueEditor_C instances (only one is in use),
-- and the editor sits inside the HUD, so IsInViewport is no use. Log every
-- instance and pick the one with soldiers loaded, preferring a visible one.
local function findEditor()
    local list = try(function() return FindAllOf("retinueEditor_C") end)
    if not list then
        log("EDITOR none found")
        return nil
    end

    local best, bestScore = nil, -1
    for i, w in ipairs(list) do
        if try(function() return w:IsValid() end) then
            local name = try(function() return w:GetFullName() end) or "?"
            local visible = try(function() return w:IsVisible() end)
            local visibility = try(function() return w:GetVisibility() end)
            local count = retinueCount(w)
            local sel = try(function() return w.selectedRetainer end)
            local hasSel = sel and try(function() return sel:IsValid() end) or false
            local squad = try(function() return w.squadID.Value end)

            log(string.format("EDITOR #%d visible=%s visibility=%s retinue=%d selected=%s squad=%s %s",
                i, tostring(visible), tostring(visibility), count, tostring(hasSel),
                tostring(squad), name))

            local score = 0
            if count > 0 then score = score + 4 end
            if hasSel then score = score + 2 end
            if visible then score = score + 1 end
            if not name:find("Default__", 1, true) and score > bestScore then
                best, bestScore = w, score
            end
        end
    end
    return best
end

local function inspectUnit(prefix, u)
    log(prefix .. " " .. unitName(u)
        .. " squad=" .. num(try(function() return u.assignedSquadID.Value end))
        .. " role=" .. num(try(function() return u.assignedUnitRole end))
        .. "/" .. num(try(function() return u.currentUnitRole end))
        .. " symbol=" .. num(try(function() return u.shieldSymbolIndex end))
        .. " cosmeticOverride=" .. tostring(try(function() return u.cosmeticEquipmentOverride end)))
    log(prefix .. "   equipment: " .. equipmentText(u.Equipment))
    log(prefix .. "   onRally:   " .. equipmentText(u.equipmentOnRally))
    log(prefix .. "   mesh:      " .. mapToText(u.equipmentMeshVariations, num))
    log(prefix .. "   texture:   " .. mapToText(u.equipmentTextureVariations, num))
    log(prefix .. "   colors:    " .. mapToText(u.equipmentColorSchemeUVs, vecText))
end

function M.inspect(_, say)
    local ed = findEditor()
    if not ed then
        say("rs_inspect: open the retinue editor first")
        return
    end

    local squad = num(try(function() return ed.squadID.Value end))
    local selected = try(function() return ed.selectedRetainer end)
    local selName = selected and try(function() return selected:IsValid() end)
        and unitName(selected) or "none"

    log(string.format("INSPECT editor squad=%s selected=%s colorA_UV=%s colorB_UV=%s heraldryA=%s heraldryB=%s",
        squad, selName,
        num(try(function() return ed.colorA_UV end)),
        num(try(function() return ed.colorB_UV end)),
        num(try(function() return ed.helardryA end)),
        num(try(function() return ed.heraldryB end))))

    local count = 0
    pcall(function()
        ed.retinue:ForEach(function(_, elem)
            local u = elem:get()
            if u and try(function() return u:IsValid() end) then
                count = count + 1
                local mark = (selName ~= "none" and unitName(u) == selName) and "*" or " "
                inspectUnit(string.format("INSPECT %s#%02d", mark, count), u)
            end
        end)
    end)

    say(string.format("rs_inspect: squad %s, %d soldiers, selected=%s (details in UE4SS.log)",
        squad, count, selName))
end

---------------------------------------------------------------------------
-- Look copying (cosmetics only: shape, texture and colors per slot)
---------------------------------------------------------------------------

-- Slots we copy. Head (6) is the face and hair: copying it would make clones.
local COPY_SLOTS = { 0, 1, 2, 3, 4, 5 }

-- State that must survive rs_reload (the undo backup) lives in a global.
RS_STATE = RS_STATE or {}

local function readByteMap(map)
    local t = {}
    pcall(function()
        map:ForEach(function(k, v) t[k:get()] = v:get() end)
    end)
    return t
end

local function readColorMap(map)
    local t = {}
    pcall(function()
        map:ForEach(function(k, v)
            local vec = v:get()
            t[k:get()] = { X = vec.X, Y = vec.Y, Z = vec.Z }
        end)
    end)
    return t
end

-- The soldier's current variation name for a slot (game's own naming), or nil.
local function variationName(u, slot)
    local n = try(function() return u:getCurrentEquipmentVariation(slot) end)
    if n == nil then return nil end
    local text = try(function() return n:ToString() end) or (type(n) == "string" and n) or nil
    if text == nil or text == "" or text == "None" then return nil end
    return text
end

-- Snapshot of a soldier's look, as plain Lua values.
local SLOT_WEAPON, SLOT_SHIELD = 1, 2

-- The soldier's battle (rally) item for an FEquipment field, e.g. wpnType.
local function battleItem(u, field)
    return try(function() return u.equipmentOnRally[field] end)
end

local function readLook(u)
    local names = {}
    for _, slot in ipairs(COPY_SLOTS) do names[slot] = variationName(u, slot) end
    return {
        names = names,
        wpnType = battleItem(u, "wpnType"),
        shieldType = battleItem(u, "shieldType"),
        mesh = readByteMap(u.equipmentMeshVariations),
        texture = readByteMap(u.equipmentTextureVariations),
        colors = readColorMap(u.equipmentColorSchemeUVs),
    }
end

-- Shape and texture variation numbers only mean the same model on the same
-- item, so weapon and shield shapes copy only between matching battle items.
-- Colors always copy (one shared palette).
local function sameItem(u, look, slot)
    if slot == SLOT_WEAPON then return battleItem(u, "wpnType") == look.wpnType end
    if slot == SLOT_SHIELD then return battleItem(u, "shieldType") == look.shieldType end
    return true
end

-- Set one entry of a TMap<EEquipmentSlot, uint8>. Returns the method that
-- worked, or nil. We don't know yet which UE4SS map API works on this game,
-- so try the likely ones in turn; the caller verifies by reading back.
local function setByteMapEntry(map, slot, value)
    if pcall(function() map:Add(slot, value) end) then return "Add" end
    if pcall(function() map:Find(slot):set(value) end) then return "Find:set" end
    return nil
end

local function sameColor(a, b)
    if not a or not b then return false end
    return math.abs(a.X - b.X) < 0.001
        and math.abs(a.Y - b.Y) < 0.001
        and math.abs(a.Z - b.Z) < 0.001
end

-- Apply a look snapshot to a soldier, slot by slot, then refresh visuals.
-- Logs every write and whether it read back correctly.
local function applyLook(u, look, label, verbose, slots)
    slots = slots or COPY_SLOTS
    local results = { ok = 0, failed = 0, otherWeapon = false }

    local function count(good) results[good and "ok" or "failed"] = results[good and "ok" or "failed"] + 1 end

    for _, slot in ipairs(slots) do
        local sn = slotName(slot)
        local shape = sameItem(u, look, slot)
        if not shape and slot == SLOT_WEAPON then results.otherWeapon = true end

        local m = look.mesh[slot]
        if shape and m ~= nil then
            local how = setByteMapEntry(u.equipmentMeshVariations, slot, m)
            local now = readByteMap(u.equipmentMeshVariations)[slot]
            local good = now == m
            count(good)
            if verbose or not good then log(string.format("%s %s mesh -> %s via %s: %s", label, sn, num(m),
                tostring(how), good and "OK" or ("FAILED (now " .. num(now) .. ")"))) end
        end

        local t = look.texture[slot]
        if shape and t ~= nil then
            local how = setByteMapEntry(u.equipmentTextureVariations, slot, t)
            local now = readByteMap(u.equipmentTextureVariations)[slot]
            local good = now == t
            count(good)
            if verbose or not good then log(string.format("%s %s texture -> %s via %s: %s", label, sn, num(t),
                tostring(how), good and "OK" or ("FAILED (now " .. num(now) .. ")"))) end
        end

        local c = look.colors[slot]
        if c ~= nil then
            local called = pcall(function()
                u:setVAMPColorSchemeUVsForSlot(slot, { X = c.X, Y = c.Y, Z = c.Z })
            end)
            local now = readColorMap(u.equipmentColorSchemeUVs)[slot]
            local good = sameColor(now, c)
            count(good)
            if verbose or not good then log(string.format("%s %s colors -> %s via setVAMPColorSchemeUVsForSlot(%s): %s",
                label, sn, vecText(c), called and "called" or "ERROR",
                good and "OK" or ("FAILED (now " .. (now and vecText(now) or "nil") .. ")"))) end
        end

        -- Rebuild the mesh the way an arrow click does: by variation name.
        -- "hidden" means the slot is empty at rest (weapon, shield): nothing to rebuild.
        local want = look.names and look.names[slot]
        if shape and want and want ~= "hidden" then
            local called = pcall(function() u:changeEquipmentVariation(slot, FName(want)) end)
            local now = variationName(u, slot)
            if verbose or not called or now ~= want then
                log(string.format("%s %s changeEquipmentVariation(%s): %s, now %s",
                    label, sn, want, called and "called" or "ERROR", tostring(now)))
            end
        end
    end

    local refreshed = pcall(function() u:SetVAMPVariationsToEquipment() end)
    if verbose or not refreshed then
        log(string.format("%s refresh SetVAMPVariationsToEquipment: %s",
            label, refreshed and "called" or "ERROR"))
    end
    return results, refreshed
end

-- Redraw the editor's preview soldier, if the editor is open.
local function refreshEditorPreview(ed)
    if ed then pcall(function() ed:redressPreviewGuyVAMP(false) end) end
end

-- Soldiers in the open editor's unit, as a Lua list of valid units.
local function editorUnits(ed)
    local units = {}
    pcall(function()
        ed.retinue:ForEach(function(_, elem)
            local u = elem:get()
            if u and try(function() return u:IsValid() end) then units[#units + 1] = u end
        end)
    end)
    return units
end

-- FSquadHandle -> number (accepts the struct or an array element wrapper).
local function handleValue(h)
    local v = try(function() return h.Value end)
    if v == nil then v = try(function() return h:get().Value end) end
    return tonumber(v)
end

local ROLE_RETAINER = 4 -- EUnitRole::Retainer

local function isRetainer(u)
    local a = try(function() return u.assignedUnitRole end)
    local c = try(function() return u.currentUnitRole end)
    return a == ROLE_RETAINER or c == ROLE_RETAINER
end

-- Every living retinue soldier in the player's own squads, grouped by squad.
-- Uses SquadComponent.PlayerSquadUIOrder (player squads only, so AI lords'
-- retinues are never touched) and the engine's unit list. Never calls
-- SquadComponent:GetSquad, which crashes the game.
local function playerRetainers()
    local sc = try(function() return FindFirstOf("SquadComponent") end)
    local eng = try(function() return FindFirstOf("RTSMultiEngineCPP") end)
    if not sc or not eng then return nil, "load a save first" end

    local playerSquads = {}
    pcall(function()
        sc.PlayerSquadUIOrder:ForEach(function(_, e)
            local id = handleValue(e)
            if id and id ~= 0 then playerSquads[id] = true end
        end)
    end)

    local bySquad, total = {}, 0
    pcall(function()
        eng.unitArr:ForEach(function(_, e)
            local u = e:get()
            if u and try(function() return u:IsValid() end)
                and try(function() return u.dead end) ~= true
                and isRetainer(u) then
                local sid = handleValue(try(function() return u.assignedSquadID end))
                if sid and playerSquads[sid] then
                    bySquad[sid] = bySquad[sid] or {}
                    table.insert(bySquad[sid], u)
                    total = total + 1
                end
            end
        end)
    end)
    return bySquad, total
end

-- The selected soldier in the open editor, or nil plus a message.
local function selectedTemplate()
    local ed = findEditor()
    local t = ed and try(function() return ed.selectedRetainer end)
    if not t or not try(function() return t:IsValid() end) then
        return nil, nil, "open the retinue editor and click the soldier to copy from"
    end
    return t, ed
end

-- Copy the template's look to every target (skipping the template itself),
-- backing everyone up first so rs undo can restore them all.
local function copyLookTo(template, targets, label, slots)
    local look = readLook(template)
    local tname = unitName(template)
    local backup, done, failedValues, otherWeapon = {}, 0, 0, 0

    for _, u in ipairs(targets) do
        if unitName(u) ~= tname then
            backup[#backup + 1] = { unit = u, name = unitName(u), look = readLook(u) }
        end
    end
    RS_STATE.undo = backup

    for _, b in ipairs(backup) do
        local r = applyLook(b.unit, look, label .. " " .. b.name, false, slots)
        done = done + 1
        failedValues = failedValues + r.failed
        if r.otherWeapon then otherWeapon = otherWeapon + 1 end
    end
    log(string.format("%s template=%s weapon=%s soldiers=%d otherWeapon=%d failedValues=%d",
        label, tname, num(look.wpnType), done, otherWeapon, failedValues))
    return done, failedValues, otherWeapon
end

-- rs copy_unit: copy the selected soldier's look to everyone in this unit.
function M.copy_unit(_, say)
    local template, ed, err = selectedTemplate()
    if not template then say("copy_unit: " .. err) return end

    local done, failed, other = copyLookTo(template, editorUnits(ed), "COPY_UNIT")
    refreshEditorPreview(ed)
    say(string.format("copy_unit: styled %d soldiers like %s%s. rs undo reverts.",
        done, unitName(template),
        failed > 0 and string.format(" (%d values FAILED, see log)", failed) or ""))
    if other > 0 then
        say(string.format("  %d carry a different weapon: they got weapon colors only. Style one, select it, rs copy_weapons.", other))
    end
end

-- rs copy_weapons: copy the selected soldier's weapon and shield look to
-- everyone in this unit who carries the same weapon.
function M.copy_weapons(_, say)
    local template, ed, err = selectedTemplate()
    if not template then say("copy_weapons: " .. err) return end

    local wpn = battleItem(template, "wpnType")
    local same = {}
    for _, u in ipairs(editorUnits(ed)) do
        if battleItem(u, "wpnType") == wpn then same[#same + 1] = u end
    end

    local done, failed = copyLookTo(template, same, "COPY_WEAPONS", { SLOT_WEAPON, SLOT_SHIELD })
    refreshEditorPreview(ed)
    say(string.format("copy_weapons: matched weapon and shield for %d soldiers carrying weapon %s%s. rs undo reverts.",
        done, num(wpn),
        failed > 0 and string.format(" (%d values FAILED, see log)", failed) or ""))
end

-- rs copy_all [go]: copy the selected soldier's look to every retinue
-- soldier you own. Without "go" it only previews what it would change.
function M.copy_all(params, say)
    local template, ed, err = selectedTemplate()
    if not template then say("copy_all: " .. err) return end

    local bySquad, total = playerRetainers()
    if not bySquad then say("copy_all: " .. tostring(total)) return end
    if total == 0 then
        say("copy_all: found no retinue soldiers in your squads (see log)")
        return
    end

    local squads = {}
    for sid, units in pairs(bySquad) do
        squads[#squads + 1] = string.format("squad %d: %d", sid, #units)
    end
    table.sort(squads)

    if (params[1] or ""):lower() ~= "go" then
        for _, line in ipairs(squads) do log("COPY_ALL preview " .. line) end
        say(string.format("copy_all PREVIEW: would style %d retinue soldiers in %d squads (%s). Type 'rs copy_all go' to apply.",
            total, #squads, table.concat(squads, ", ")))
        return
    end

    local all = {}
    for _, units in pairs(bySquad) do
        for _, u in ipairs(units) do all[#all + 1] = u end
    end
    local done, failed, other = copyLookTo(template, all, "COPY_ALL")
    refreshEditorPreview(ed)
    say(string.format("copy_all: styled %d soldiers in %d squads like %s%s. rs undo reverts.",
        done, #squads, unitName(template),
        failed > 0 and string.format(" (%d values FAILED, see log)", failed) or ""))
    if other > 0 then
        say(string.format("  %d carry a different weapon: they got weapon colors only. Style one, select it, rs copy_weapons.", other))
    end
end

---------------------------------------------------------------------------
-- rs snap / rs diff: what exactly does one click in the editor change?
---------------------------------------------------------------------------

local EQUIP_FIELDS = { "bodyType", "headType", "wpnType", "shieldType",
    "coifType", "helmetType", "bonusType" }
local GOOD_SLOTS = { "weapon", "shield", "armor", "helmet", "Mount", "bonus" }
local EDITOR_FIELDS = { "ID_Body", "ID_Helmet", "ID_Weapon", "ID_Shield", "ID_Mount",
    "isTwoHanded", "isSpear", "Size", "maxSize", "heavyArmorPriceFull" }

-- Flatten everything we can read about a soldier (and the editor) into
-- key -> text, so two snapshots can be compared key by key.
local function snapshot(u, ed)
    local s = {}
    local function put(k, v) s[k] = tostring(v) end

    for _, f in ipairs(EQUIP_FIELDS) do
        put("Equipment." .. f, num(try(function() return u.Equipment[f] end)))
        put("OnRally." .. f, num(try(function() return u.equipmentOnRally[f] end)))
    end
    for k, v in pairs(readByteMap(u.equipmentMeshVariations)) do put("mesh." .. slotName(k), num(v)) end
    for k, v in pairs(readByteMap(u.equipmentTextureVariations)) do put("texture." .. slotName(k), num(v)) end
    for k, v in pairs(readColorMap(u.equipmentColorSchemeUVs)) do put("colors." .. slotName(k), vecText(v)) end
    put("shieldSymbolIndex", num(try(function() return u.shieldSymbolIndex end)))
    put("cosmeticOverride", try(function() return u.cosmeticEquipmentOverride end))
    put("role", num(try(function() return u.assignedUnitRole end)))

    pcall(function()
        u.customUnitData:ForEach(function(k, v)
            local key = try(function() return k:get():ToString() end) or "?"
            local val = try(function() return v:get():ToString() end) or "?"
            put("data." .. key, val)
        end)
    end)

    local gi = 0
    pcall(function()
        u.assignedMilitaryEquipment:ForEach(function(_, e)
            gi = gi + 1
            local g = e:get()
            put(string.format("goods[%d]", gi), num(try(function() return g.Type end))
                .. " x" .. num(try(function() return g.amt end)))
        end)
    end)
    put("goods.count", gi)

    for slot = 0, 6 do
        put("GetEquippedID." .. slotName(slot),
            num(try(function() return u:GetEquippedID(slot) end)))
        put("variationName." .. slotName(slot), variationName(u, slot) or "nil")
    end

    if ed then
        for _, f in ipairs(EDITOR_FIELDS) do
            put("editor." .. f, num(try(function() return ed[f] end)))
        end
        for _, g in ipairs(GOOD_SLOTS) do
            put("editor.Equipment." .. g, num(try(function() return ed.Equipment[g].Type end))
                .. " x" .. num(try(function() return ed.Equipment[g].amt end)))
        end
    end
    return s
end

function M.snap(_, say)
    local template, ed, err = selectedTemplate()
    if not template then say("snap: " .. err) return end
    local data = snapshot(template, ed)
    local n = 0
    for k, v in pairs(data) do n = n + 1; log("SNAP " .. k .. " = " .. v) end
    RS_STATE.snap = { name = unitName(template), data = data }
    say(string.format("snap: recorded %d values for %s. Make ONE change, then rs diff.",
        n, unitName(template)))
end

function M.diff(_, say)
    local snap = RS_STATE.snap
    if not snap then say("diff: run rs snap first") return end
    local u, ed, err = selectedTemplate()
    if not u then say("diff: " .. err) return end
    if unitName(u) ~= snap.name then
        say("diff: WARNING selected soldier changed since snap (" .. snap.name
            .. " -> " .. unitName(u) .. ")")
    end

    local now = snapshot(u, ed)
    local keys, seen = {}, {}
    for k in pairs(snap.data) do keys[#keys + 1] = k; seen[k] = true end
    for k in pairs(now) do if not seen[k] then keys[#keys + 1] = k end end
    table.sort(keys)

    local changes = 0
    for _, k in ipairs(keys) do
        local a, b = snap.data[k], now[k]
        if a ~= b then
            changes = changes + 1
            say(string.format("  %s: %s -> %s", k, tostring(a), tostring(b)))
        end
    end
    say(string.format("diff: %d values changed for %s", changes, unitName(u)))
    RS_STATE.snap = { name = unitName(u), data = now } -- chain: next diff is vs now
end

---------------------------------------------------------------------------
-- Presets: named looks saved to RetinueStyler/presets.lua
---------------------------------------------------------------------------
-- A preset has a base look (every slot) plus weapon looks per battle weapon
-- type, because weapon and shield shapes only fit their own item:
--   { base = <look>, weapons = { [wpnType] = <weapon and shield look> },
--     savedFrom = "...", savedAt = "..." }

local LOOK_PARTS = { "names", "mesh", "texture", "colors" }
local WEAPON_SLOTS = { SLOT_WEAPON, SLOT_SHIELD }

-- Presets live next to the game's own saves, so reinstalling or updating the
-- mod (Vortex purges its folder) never deletes them:
--   %LOCALAPPDATA%\ManorLords\Saved\RetinueStyler-presets.lua
-- If that folder can't be written, fall back to the mod folder.
-- Versions up to 0.5.0 kept presets.lua in the mod folder; it is migrated.
local SCRIPT_DIR = debug.getinfo(1, "S").source:sub(2):match("^(.*[\\/])") or ""
local LEGACY_PRESET_FILE = SCRIPT_DIR .. "..\\presets.lua"

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local text = f:read("a")
    f:close()
    return text
end

-- Opening for append leaves an existing file untouched (or creates an empty
-- one) and proves the folder is writable.
local function canWrite(path)
    local f = io.open(path, "a")
    if not f then return false end
    f:close()
    return true
end

local presetFileCache = nil

local function presetFile()
    if presetFileCache then return presetFileCache end
    local base = os.getenv("LOCALAPPDATA")
    if base and base ~= "" then
        local p = base .. "\\ManorLords\\Saved\\RetinueStyler-presets.lua"
        if canWrite(p) then
            presetFileCache = p
            return p
        end
    end
    presetFileCache = SCRIPT_DIR .. "..\\presets.lua"
    return presetFileCache
end

-- Plain Lua table -> readable Lua source (sorted keys, stable diffs).
local function serialize(v, indent)
    indent = indent or ""
    local t = type(v)
    if t == "number" then
        if v == math.floor(v) then return tostring(math.floor(v)) end
        return string.format("%.4g", v)
    elseif t == "string" then
        return string.format("%q", v)
    elseif t == "boolean" then
        return tostring(v)
    elseif t ~= "table" then
        return "nil"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == "number"
    end)
    if #keys == 0 then return "{}" end
    local inner = indent .. "    "
    local parts = {}
    for _, k in ipairs(keys) do
        local ks
        if type(k) == "number" then
            ks = "[" .. tostring(k) .. "]"
        elseif k:match("^[%a_][%w_]*$") then
            ks = k
        else
            ks = "[" .. string.format("%q", k) .. "]"
        end
        parts[#parts + 1] = inner .. ks .. " = " .. serialize(v[k], inner)
    end
    return "{\n" .. table.concat(parts, ",\n") .. ",\n" .. indent .. "}"
end

local function parsePresets(text, chunkName)
    if not text or text:match("^%s*$") then return {} end
    local chunk, err = load(text, chunkName, "t", {})
    if not chunk then return nil, chunkName .. " has an error: " .. tostring(err) end
    local ok, data = pcall(chunk)
    if not ok or type(data) ~= "table" then return nil, chunkName .. " did not load: " .. tostring(data) end
    return data
end

local savePresets -- defined below; loadPresets uses it to migrate

-- All presets as a table (empty if none are saved yet).
local function loadPresets()
    local path = presetFile()
    local data, err = parsePresets(readFile(path), "presets file")
    if not data then return nil, err end

    -- One-time migration from the old mod-folder location.
    if next(data) == nil and path ~= LEGACY_PRESET_FILE then
        local legacy = readFile(LEGACY_PRESET_FILE)
        if legacy and not legacy:match("^%s*$") then
            local old, oerr = parsePresets(legacy, "old presets.lua")
            if old and next(old) ~= nil then
                local ok, werr = savePresets(old)
                if ok then
                    os.rename(LEGACY_PRESET_FILE, LEGACY_PRESET_FILE .. ".migrated")
                    log("PRESETS migrated from " .. LEGACY_PRESET_FILE .. " to " .. path)
                    return old
                end
                log("PRESETS migration failed: " .. tostring(werr))
                return old
            elseif oerr then
                log("PRESETS old file unreadable: " .. oerr)
            end
        end
    end
    return data
end

-- Write all presets: to a temp file first, then swap it in.
savePresets = function(presets)
    local path = presetFile()
    local text = "-- RetinueStyler presets. Written by the mod; safe to edit by hand.\nreturn "
        .. serialize(presets) .. "\n"
    local tmp = path .. ".tmp"
    local f, err = io.open(tmp, "w")
    if not f then return false, "cannot write presets: " .. tostring(err) end
    f:write(text)
    f:close()
    os.remove(path)
    local ok, rerr = os.rename(tmp, path)
    if not ok then return false, "cannot replace the presets file: " .. tostring(rerr) end
    return true
end

local function presetName(params)
    local n = params[1]
    if not n or not n:match("^[%w_%-]+$") then return nil end
    return n:lower()
end

-- Only the weapon and shield slots of a look.
local function weaponLook(look)
    local w = { wpnType = look.wpnType, shieldType = look.shieldType }
    for _, part in ipairs(LOOK_PARTS) do
        w[part] = {}
        for _, slot in ipairs(WEAPON_SLOTS) do w[part][slot] = look[part][slot] end
    end
    return w
end

local function weaponTypesText(p)
    local types = {}
    for wt in pairs(p.weapons or {}) do types[#types + 1] = num(wt) end
    table.sort(types)
    return #types > 0 and table.concat(types, ", ") or "none"
end

-- The look to apply to soldier u: the preset's base, with the weapon and
-- shield look for u's weapon type if the preset has one.
local function lookFor(p, u)
    local look = { names = {}, mesh = {}, texture = {}, colors = {},
        wpnType = p.base.wpnType, shieldType = p.base.shieldType }
    for _, part in ipairs(LOOK_PARTS) do
        for slot, v in pairs(p.base[part] or {}) do look[part][slot] = v end
    end
    local w = p.weapons and p.weapons[battleItem(u, "wpnType")]
    if w then
        look.wpnType, look.shieldType = w.wpnType, w.shieldType
        for _, part in ipairs(LOOK_PARTS) do
            for slot, v in pairs(w[part] or {}) do look[part][slot] = v end
        end
    end
    return look
end

-- rs save_style <name>: save the selected soldier's whole look. Weapon looks
-- already in the preset for OTHER weapon types are kept.
function M.save_style(params, say)
    local name = presetName(params)
    if not name then say("save_style: usage rs save_style <name> (letters, digits, - and _)") return end
    local template, _, err = selectedTemplate()
    if not template then say("save_style: " .. err) return end

    local presets, lerr = loadPresets()
    if not presets then say("save_style: " .. lerr) return end

    local look = readLook(template)
    local p = presets[name] or {}
    p.base = look
    p.weapons = p.weapons or {}
    if look.wpnType and look.wpnType ~= 0 then p.weapons[look.wpnType] = weaponLook(look) end
    p.savedFrom = unitName(template)
    p.savedAt = os.date("%Y-%m-%d %H:%M")
    presets[name] = p

    local ok, werr = savePresets(presets)
    if not ok then say("save_style: " .. werr) return end
    say(string.format("save_style: saved '%s' from %s (weapon looks: %s)",
        name, unitName(template), weaponTypesText(p)))
end

-- rs save_weapon <name>: add the selected soldier's weapon and shield look
-- to an existing preset, for their weapon type only.
function M.save_weapon(params, say)
    local name = presetName(params)
    if not name then say("save_weapon: usage rs save_weapon <name>") return end
    local template, _, err = selectedTemplate()
    if not template then say("save_weapon: " .. err) return end

    local presets, lerr = loadPresets()
    if not presets then say("save_weapon: " .. lerr) return end
    local p = presets[name]
    if not p then say("save_weapon: no style '" .. name .. "'; use rs save_style first") return end

    local look = readLook(template)
    if not look.wpnType or look.wpnType == 0 then say("save_weapon: this soldier has no battle weapon") return end
    p.weapons = p.weapons or {}
    p.weapons[look.wpnType] = weaponLook(look)

    local ok, werr = savePresets(presets)
    if not ok then say("save_weapon: " .. werr) return end
    say(string.format("save_weapon: '%s' now has weapon looks for: %s", name, weaponTypesText(p)))
end

-- rs apply_style <name> [all [go]]: style the open unit, or (with "all")
-- every retinue soldier you own; "all" alone only previews.
function M.apply_style(params, say)
    local name = presetName(params)
    if not name then say("apply_style: usage rs apply_style <name> [all [go]]") return end
    local presets, lerr = loadPresets()
    if not presets then say("apply_style: " .. lerr) return end
    local p = presets[name]
    if not p or not p.base then say("apply_style: no style '" .. name .. "' (rs styles lists them)") return end

    local scope = (params[2] or ""):lower()
    local targets, where = {}, ""
    if scope == "all" then
        local bySquad, total = playerRetainers()
        if not bySquad then say("apply_style: " .. tostring(total)) return end
        local nsq = 0
        for _, units in pairs(bySquad) do
            nsq = nsq + 1
            for _, u in ipairs(units) do targets[#targets + 1] = u end
        end
        where = string.format("%d retinue soldiers in %d squads", #targets, nsq)
        if (params[3] or ""):lower() ~= "go" then
            say(string.format("apply_style PREVIEW: '%s' would style %s. Type 'rs apply_style %s all go' to apply.",
                name, where, name))
            return
        end
    else
        local ed = findEditor()
        if not ed or retinueCount(ed) == 0 then
            say("apply_style: open the retinue editor (or add 'all' for every retinue soldier)")
            return
        end
        targets = editorUnits(ed)
        where = string.format("%d soldiers in this unit", #targets)
    end

    local backup = {}
    for _, u in ipairs(targets) do
        backup[#backup + 1] = { unit = u, name = unitName(u), look = readLook(u) }
    end
    RS_STATE.undo = backup

    local failed, colorsOnly = 0, 0
    for _, b in ipairs(backup) do
        local r = applyLook(b.unit, lookFor(p, b.unit), "APPLY " .. name .. " " .. b.name, false)
        failed = failed + r.failed
        if r.otherWeapon then colorsOnly = colorsOnly + 1 end
    end
    refreshEditorPreview(findEditor())
    log(string.format("APPLY %s targets=%d colorsOnly=%d failedValues=%d", name, #backup, colorsOnly, failed))

    say(string.format("apply_style: '%s' applied to %s%s. rs undo reverts.", name, where,
        failed > 0 and string.format(" (%d values FAILED, see log)", failed) or ""))
    if colorsOnly > 0 then
        say(string.format("  %d carry a weapon this style has no look for: weapon colors only. Style one, then rs save_weapon %s.",
            colorsOnly, name))
    end
end

-- rs styles: list saved presets.
function M.styles(_, say)
    local presets, lerr = loadPresets()
    if not presets then say("styles: " .. lerr) return end
    local names = {}
    for n in pairs(presets) do names[#names + 1] = n end
    table.sort(names)
    if #names == 0 then say("styles: none saved yet (rs save_style <name>); file: " .. presetFile()) return end
    for _, n in ipairs(names) do
        local p = presets[n]
        say(string.format("  %s  (weapon looks: %s; saved %s)", n, weaponTypesText(p), tostring(p.savedAt)))
    end
    say(string.format("styles: %d saved in %s", #names, presetFile()))
end

-- rs delete_style <name>
function M.delete_style(params, say)
    local name = presetName(params)
    if not name then say("delete_style: usage rs delete_style <name>") return end
    local presets, lerr = loadPresets()
    if not presets then say("delete_style: " .. lerr) return end
    if not presets[name] then say("delete_style: no style '" .. name .. "'") return end
    presets[name] = nil
    local ok, werr = savePresets(presets)
    if not ok then say("delete_style: " .. werr) return end
    say("delete_style: deleted '" .. name .. "'")
end

-- The commands players can run with "rs <command>". Everything else (find,
-- inspect, snap, diff, work in progress) needs developer mode: a dev.txt file
-- in the mod folder. main.lua enforces this.
M.PLAYER_COMMANDS = {
    copy_unit = true, copy_all = true, copy_weapons = true,
    save_style = true, save_weapon = true, apply_style = true,
    styles = true, delete_style = true, undo = true, help = true,
}

-- rs help: the player-facing commands.
local HELP = {
    "RetinueStyler " .. M.VERSION .. ". Open the retinue editor and click a knight first.",
    "  rs copy_unit                 style this unit like the selected knight   (Ctrl+Shift+C)",
    "  rs copy_all [go]             preview / style every retinue knight you own",
    "  rs copy_weapons              match weapon look for knights with the same weapon",
    "  rs save_style <name>         save the selected knight's look as a preset",
    "  rs save_weapon <name>        add this knight's weapon look to a preset",
    "  rs apply_style <name> [all [go]]  apply a preset to this unit / everyone",
    "  rs styles | rs delete_style <name>",
    "  rs undo                      revert the last change                     (Ctrl+Shift+Z)",
}

function M.help(_, say)
    for _, line in ipairs(HELP) do say(line) end
end

-- rs undo: restore everyone changed by the last copy.
function M.undo(_, say)
    local list = RS_STATE.undo
    if type(list) ~= "table" or #list == 0 then
        say("undo: nothing to undo")
        return
    end
    local restored, failed = 0, 0
    for _, b in ipairs(list) do
        if try(function() return b.unit:IsValid() end) then
            local r = applyLook(b.unit, b.look, "UNDO " .. b.name, false)
            restored = restored + 1
            failed = failed + r.failed
        end
    end
    refreshEditorPreview(findEditor())
    RS_STATE.undo = nil
    say(string.format("undo: restored %d soldiers%s", restored,
        failed > 0 and string.format(" (%d values FAILED, see log)", failed) or ""))
end

return M
