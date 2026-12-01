-- commandscreen.lua : test-server command macro manager for DST mobile (mw_macro)
-- Load with: MW_L("http://192.168.254.143:8080/commandscreen.lua")
-- Matching uses the same cleanup rules as mw-compare, so lines that the game rewrote
-- ([[x]] -> "x", ("x") -> "x", non-ASCII escapes, trailing --M tags) still count as installed.
-- Parts whose label starts with Alternative / Remove / Optional get their own sub-row:
--   Alternative = replaces the part right before it (only one of them is saved at a time)
--   Remove      = one-shot, never saved, never part of the clip's own Run
--   Optional    = separate Install / Disable, not needed for the clip to count as enabled

-- Offline use: tap "Save Offline" once while online (stores this file, btnplacer.lua and contents.json in
-- the game's storage). "Local first / Online first" picks which copy is tried first; the other is the fallback.
-- Open it offline later with MW_LO() (paste it once into the macro).

local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local Image = require "widgets/image"
local ImageButton = require "widgets/imagebutton"

local TEST_BASE = rawget(_G, "MW_TB") or "http://192.168.254.143:8080/"
local JSON_URL = rawget(_G, "MW_TJ") or (TEST_BASE:gsub("/+$", "") .. "/contents.json")
local DIM = rawget(_G, "MW_CSA") or .18 -- keep the game visible behind the command screen
local NL = string.char(10)

local function pc(f, ...)
    local ok, res = pcall(f, ...)
    return ok and res or nil
end

local function say(m, q)
    local f = rawget(_G, "MW_P")
    if f then
        f(m, q)
    else
        print(tostring(m))
    end
end

local function split(s)
    local t = {}
    if s then
        for l in s:gmatch("[^" .. NL .. "]+") do
            t[#t + 1] = l
        end
    end
    return t
end

local function partNeedsHost(p)
    if not p then return false end
    if p.mode == "remote" then return true end
    local txt = tostring(p.text or "")
    return txt:find("SendRemoteExecute", 1, true) ~= nil
        or txt:find("LocalRemoteExecute", 1, true) ~= nil
end

local function clipNeedsHost(c)
    if not c or not c.parts then return false end
    for _, p in ipairs(c.parts) do
        if partNeedsHost(p) then return true end
    end
    return false
end

local function withHostTag(name, needsHost)
    local s = tostring(name or "")
    if needsHost then
        return s .. " (host required)"
    end
    return s
end

---------------------------------------------------------------- offline store
-- Text files live in the game's root storage (flat names, plain text, no subfolders).
-- Big files are cut into chunks; an index file "mw_off_<name>" holds  chunks|length|hash.
-- Mode file "mw_off_mode": "1" = use the offline copy first, anything else = try the network first.
local OFF_CHUNK = 30000

local function hashOf(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return string.format("%08x", h)
end

local function getP(name, cb)
    local ok = pcall(function()
        TheSim:GetPersistentString(name, function(o, d) cb(o and d or nil) end)
    end)
    if not ok then cb(nil) end
end

local function setP(name, data, cb)
    local ok = pcall(function()
        TheSim:SetPersistentString(name, data, false, function() if cb then cb() end end)
    end)
    if not ok and cb then cb() end
end

local function offSave(name, text, cb) -- cb(ok, info)
    local parts = {}
    for i = 1, math.max(1, #text), OFF_CHUNK do parts[#parts + 1] = text:sub(i, i + OFF_CHUNK - 1) end
    local function step(i)
        if i > #parts then
            setP("mw_off_" .. name, #parts .. "|" .. #text .. "|" .. hashOf(text), function() cb(true, #text) end)
            return
        end
        setP("mw_off_" .. name .. "_" .. i, parts[i], function() step(i + 1) end)
    end
    step(1)
end

local function offLoad(name, cb) -- cb(text) or cb(nil, why)
    getP("mw_off_" .. name, function(idx)
        local n, len, h = tostring(idx or ""):match("^(%d+)|(%d+)|(%x+)")
        if not n then cb(nil, "no offline copy of " .. name) return end
        n, len = tonumber(n), tonumber(len)
        local acc = {}
        local function step(i)
            if i > n then
                local t = table.concat(acc)
                if #t == len and hashOf(t) == h then cb(t) else cb(nil, "offline " .. name .. " is damaged") end
                return
            end
            getP("mw_off_" .. name .. "_" .. i, function(c)
                if not c then cb(nil, "offline " .. name .. " is incomplete") return end
                acc[i] = c
                step(i + 1)
            end)
        end
        step(1)
    end)
end

-- One-line command that starts this screen from the stored copy (same text as MW_open_offline.txt).
local OPENER = [==[TheSim:GetPersistentString([[mw_off_cs]],function(ok,x) local n=ok and x and tonumber(x:match([[^(%d+)|]])) if not n then Networking_SystemMessage([[no offline copy: tap Save Offline once]]) return end local t,i={},0 local function g() i=i+1 if i>n then local f,e=loadstring(table.concat(t),[[=mwoff]]) if not f then Networking_SystemMessage([[syntax: ]]..tostring(e)) return end local o,r=pcall(f) if not o then Networking_SystemMessage([[run: ]]..tostring(r)) end return end TheSim:GetPersistentString([[mw_off_cs_]]..i,function(k,d) if not k then Networking_SystemMessage([[offline copy incomplete]]) return end t[i]=d g() end) end g() end) --RUN]==]

-- Put the opener into the console history so the console only needs: open, up-arrow, run (local mode).
local function queueOpener()
    local cs = rawget(_G, "ConsoleScreenSettings")
    if not (cs and type(cs.AddLastExecutedCommand) == "function") then return false end
    local ok = pcall(function()
        cs:AddLastExecutedCommand(OPENER, false)
        if type(cs.Save) == "function" then cs:Save() end
    end)
    return ok
end

-- cb(text, source). Network first unless the mode file says offline first; always falls back to the other.
local function getText(url, name, cb)
    local function net(fallback)
        TheSim:QueryServer(url, function(a, b)
            if a and b and #a > 0 then
                cb(a, "online")
            elseif fallback then
                offLoad(name, function(t, why) cb(t, t and "offline copy" or why) end)
            else
                cb(nil, "fetch failed: " .. url)
            end
        end, "GET")
    end
    getP("mw_off_mode", function(m)
        if m and m:sub(1, 1) == "1" then
            offLoad(name, function(t) if t then cb(t, "offline copy") else net(false) end end)
        else
            net(true)
        end
    end)
end

-- Download the three files and store them; cb(done, msg)
local function saveAllOffline(progress, cb)
    local base = TEST_BASE:gsub("/+$", "")
    local jobs = {
        { JSON_URL, "json", "command list" },
        { base .. "/btnplacer.lua", "bp", "button placer" },
        { base .. "/commandscreen.lua", "cs", "macro manager" },
    }
    local function nextJob(i)
        if i > #jobs then cb(true, "Offline copy saved (" .. #jobs .. " files).") return end
        local u, n, lab = jobs[i][1], jobs[i][2], jobs[i][3]
        progress("Downloading " .. lab .. " (" .. i .. "/" .. #jobs .. ")...")
        TheSim:QueryServer(u, function(a, b)
            if not (a and b and #a > 0) then cb(false, "Could not download " .. lab .. ": " .. u) return end
            progress("Saving " .. lab .. " (" .. #a .. " chars)...")
            offSave(n, a, function()
                offLoad(n, function(t, why)
                    if t ~= a then cb(false, "Check failed for " .. lab .. ": " .. tostring(why or "mismatch")) return end
                    nextJob(i + 1)
                end)
            end)
        end, "GET")
    end
    nextJob(1)
end

---------------------------------------------------------------- matching (port of mw-compare)
local function canon(s)
    s = s:gsub("%[%[([^%]\"\n]*)%]%]", '"%1"')
    s = s:gsub("([^%w_%]%)\"'])%((\"[^\"]*\")%)", "%1%2")
    s = s:gsub("require%s*%(%s*(\"[^\"]*\")%s*%)", "require%1")
    s = s:gsub("[\128-\255]", function(c) return "\\" .. c:byte() end)
    return s
end

local function norm(s, isMacro)
    s = tostring(s == nil and "" or s)
    s = s:gsub("^KLEI%s+%d+%s*%*?", "")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    if isMacro then
        s = s:sub(2)
        s = s:gsub("^@[^|]+|", "")
    end
    s = s:gsub("SetPosition%s*%(%s*%((.-)%-w%.x%)%s*/%s*k%s*,%s*%((.-)%-w%.y%)%s*/%s*k%s*%)", "SetPosition((X-w.x)/k,(Y-w.y)/k)")
    s = s:gsub("%s*%-%-M%S*%s*$", "")
    s = s:gsub("%s*%-%-RUN%s*$", "")
    s = s:gsub("%s+$", "")
    return canon(s)
end

local function prefixLen(a, b)
    local n, i = math.min(#a, #b), 0
    while i + 16 <= n and a:sub(i + 1, i + 16) == b:sub(i + 1, i + 16) do i = i + 16 end
    while i < n and a:byte(i + 1) == b:byte(i + 1) do i = i + 1 end
    return i
end

local function suffixLen(a, b, skip)
    local n, i = math.min(#a, #b) - skip, 0
    local la, lb = #a, #b
    while i + 16 <= n and a:sub(la - i - 15, la - i) == b:sub(lb - i - 15, lb - i) do i = i + 16 end
    while i < n and a:byte(la - i) == b:byte(lb - i) do i = i + 1 end
    return i
end

---------------------------------------------------------------- data layer
local D = { clips = {}, P = {}, byN = {}, fz = {}, macro = {}, off = {}, mo = {}, oo = {}, pm = {}, po = {}, orig = "", bak = false }

-- a part is managed (saved in mw_macro) when it ends with --M and is not a --RUN one-shot
local function savedLine(p)
    local t = p and p.text
    if not t or not t:find("--M", 1, true) or t:find("--RUN", 1, true) then return nil end
    local tag = t:match("%-%-M:([%w_,]+)%s*$")
    return (p.mode == "remote" and "R" or "L") .. (tag and ("@" .. tag .. "|") or "") .. t
end

local function kindOf(p)
    local k = tostring(p.label or ""):lower():match("^%s*(%a+)")
    if k == "alternative" or k == "remove" or k == "optional" then return k end
end

local function build(list)
    D.clips, D.P, D.byN, D.fz = {}, {}, {}, {}
    for i, e in ipairs(list) do
        local c = {
            i = i,
            num = tostring(e.number or i),
            label = tostring(e.label or ""),
            parts = e.parts or {},
            pis = {},     -- every saved part of the clip (main, alternatives, optional)
            slots = {},   -- one slot per saved position; alternatives share the slot of the part before them
            extras = {},  -- parts shown as their own sub-row
            skip = {},    -- part numbers the clip's own Run leaves out
        }
        local last
        for k, p in ipairs(c.parts) do
            local kind = kindOf(p)
            local l = kind ~= "remove" and savedLine(p) or nil
            local pi
            if l then
                pi = #D.P + 1
                local n = norm(l, true)
                D.P[pi] = { c = i, line = l, n = n, part = p }
                c.pis[#c.pis + 1] = pi
                D.byN[n] = D.byN[n] or {}
                table.insert(D.byN[n], pi)
            end
            if kind then
                local x = { kind = kind, k = k, p = p }
                if kind == "alternative" and pi and last then
                    table.insert(last.pis, pi)
                    x.pi, x.slot = pi, last
                elseif kind == "optional" and pi then
                    local sl = { pis = { pi }, k = k, opt = true }
                    c.slots[#c.slots + 1] = sl
                    x.pi, x.slot = pi, sl
                end
                c.extras[#c.extras + 1] = x
                c.skip[k] = true
            elseif pi then
                last = { pis = { pi }, k = k }
                c.slots[#c.slots + 1] = last
            else
                last = nil
            end
        end
        c.needsHost = clipNeedsHost(c)
        D.clips[i] = c
    end
end

local function fuzzy(n, used)
    if #n < 30 then return nil end
    local best, bs, bp = nil, 0, 0
    for pi, p in ipairs(D.P) do
        if not used[pi] and #p.n >= 30 then
            local pl = prefixLen(n, p.n)
            local su = suffixLen(n, p.n, pl)
            if pl + su > bs then best, bs, bp = pi, pl + su, pl end
        end
    end
    if not best then return nil end
    local mn = math.min(#n, #D.P[best].n)
    if (bp >= 40 and bp >= 0.4 * mn) or (bs >= 60 and bs >= 0.6 * mn) then return best end
    return nil
end

-- which published part does each saved line belong to? (hit = same text, changed = edited version)
local function ownerMap(lines)
    local res, used, rest = {}, {}, {}
    for i, l in ipairs(lines) do
        local n = norm(l, true)
        local lst, pick = D.byN[n], nil
        if lst then
            for _, pi in ipairs(lst) do
                if not used[pi] then pick = pi break end
            end
            pick = pick or lst[1]
        end
        if pick then
            res[i] = { pi = pick, kind = "hit", all = lst }
            used[pick] = true
        else
            rest[#rest + 1] = { i, n }
        end
    end
    for _, u in ipairs(rest) do
        local pi = D.fz[u[2]]
        if pi == nil or used[pi] then
            pi = fuzzy(u[2], used) or false
            D.fz[u[2]] = pi
        end
        if pi then
            res[u[1]] = { pi = pi, kind = "changed" }
            used[pi] = true
        end
    end
    return res
end

local function reindex()
    D.mo, D.oo = ownerMap(D.macro), ownerMap(D.off)
    D.pm, D.po = {}, {}
    -- a line shared by two clips (same helper text) counts for every clip that has it
    for _, o in pairs(D.mo) do
        for _, x in ipairs(o.all or { o.pi }) do D.pm[x] = o.kind end
    end
    for _, o in pairs(D.oo) do
        for _, x in ipairs(o.all or { o.pi }) do D.po[x] = o.kind end
    end
end

local function slotState(sl)
    local on, off, ch = false, false, false
    for _, pi in ipairs(sl.pis) do
        if D.pm[pi] then
            on = true
            if D.pm[pi] == "changed" then ch = true end
        elseif D.po[pi] then
            off = true
        end
    end
    return on, off, ch
end

-- optional parts never count; an alternative in place of its base counts as that slot
local function status(c)
    local n, on, off, ch = 0, 0, 0, 0
    for _, sl in ipairs(c.slots) do
        if not sl.opt then
            n = n + 1
            local a, b, k = slotState(sl)
            if a then
                on = on + 1
                if k then ch = ch + 1 end
            elseif b then
                off = off + 1
            end
        end
    end
    if n == 0 then return "tool" end
    if on == n then return "on", ch, on, n end
    if off == n then return "off", 0, off, n end
    if on + off == 0 then return "none", 0, 0, n end
    return "partial", ch, on, n
end

local function save()
    if not D.bak then
        D.bak = true
        TheSim:SetPersistentString("mw_macro_sv", D.orig or "", false)
    end
    TheSim:SetPersistentString("mw_macro", table.concat(D.macro, NL), false)
    TheSim:SetPersistentString("mw_macro_off", table.concat(D.off, NL), false)
end

-- keeps clip order: goes after the last saved line that belongs to the same or an earlier clip
local function insertLine(line, ci)
    local best = 0
    for i = 1, #D.macro do
        local o = D.mo[i]
        if o and D.P[o.pi].c <= ci then best = i end
    end
    table.insert(D.macro, best + 1, line)
    reindex()
end

local function takeOwned(list, own, pis, keep)
    local set, moved, rest = {}, {}, {}
    for _, pi in ipairs(pis) do set[pi] = true end
    for i, l in ipairs(list) do
        local o, hit = own[i], false
        if o then
            for _, x in ipairs(o.all or { o.pi }) do
                if set[x] then hit = true end
            end
        end
        if hit and not (keep and keep(o)) then
            moved[#moved + 1] = l
        else
            rest[#rest + 1] = l
        end
    end
    return moved, rest
end

local function install(c)
    local n = 0
    for _, sl in ipairs(c.slots) do
        if not sl.opt then
            local a, b = slotState(sl)
            if not a and not b then
                insertLine(D.P[sl.pis[1]].line, c.i)
                n = n + 1
            end
        end
    end
    save()
    return n
end

local function disablePis(c, pis)
    -- a shared line stays while another clip that uses it is still enabled
    local function keep(o)
        for _, x in ipairs(o.all or { o.pi }) do
            local oc = D.P[x].c
            if oc ~= c.i and status(D.clips[oc]) == "on" then return true end
        end
    end
    local moved
    moved, D.macro = takeOwned(D.macro, D.mo, pis, keep)
    for _, l in ipairs(moved) do D.off[#D.off + 1] = l end
    reindex()
    save()
    return #moved
end

local function enablePis(c, pis)
    local moved
    moved, D.off = takeOwned(D.off, D.oo, pis)
    reindex()
    for _, l in ipairs(moved) do insertLine(l, c.i) end
    save()
    return #moved
end

local function installPart(c, pi)
    insertLine(D.P[pi].line, c.i)
    save()
end

-- make `pi` the saved member of its slot: the other members are replaced in place
local function useMember(c, sl, pi)
    if D.pm[pi] then return false end
    if D.po[pi] then
        local _, rest = takeOwned(D.off, D.oo, { pi })
        D.off = rest
        reindex()
    end
    local others = {}
    for _, m in ipairs(sl.pis) do
        if m ~= pi then others[m] = true end
    end
    local function strip(list, own)
        local keep, pos = {}, nil
        for i, l in ipairs(list) do
            local o = own[i]
            local replace = false
            if o then
                for _, x in ipairs(o.all or { o.pi }) do
                    if others[x] then replace = true break end
                end
            end
            if replace then
                pos = pos or (#keep + 1)
            else
                keep[#keep + 1] = l
            end
        end
        return keep, pos
    end
    local mk, mpos = strip(D.macro, D.mo)
    local ok, opos = strip(D.off, D.oo)
    D.macro, D.off = mk, ok
    local line = D.P[pi].line
    if mpos then
        table.insert(D.macro, mpos, line)
        reindex()
    elseif opos then
        table.insert(D.off, opos, line)
        reindex()
    else
        reindex()
        insertLine(line, c.i)
    end
    save()
    return true
end

local function execPart(p, n)
    local player = rawget(_G, "ThePlayer") or (rawget(_G, "ConsoleCommandPlayer") and ConsoleCommandPlayer())
    local me = "," .. tostring(player and player.prefab) .. ","
    local t = p.text
    local tag = t and t:match("%-%-M:([%w_,]+)%s*$")
    if not t or (tag and not ("," .. tag .. ","):find(me, 1, true)) then return 0 end
    local ok, e = pcall(function()
        if p.mode == "remote" then
            local x, _, z = TheSim:ProjectScreenPos(TheSim:GetPosition())
            TheNet:SendRemoteExecute(t, x, z)
        else
            ExecuteConsoleCommand(t)
        end
    end)
    if not ok then say("part " .. tostring(n) .. ": " .. tostring(e)) end
    return 1
end

-- the clip's own Run: its main parts in order, an active alternative standing in for its base,
-- never the Remove / Optional / not-active Alternative parts
local function run(c)
    local slotAt = {}
    for _, sl in ipairs(c.slots) do
        if not sl.opt then slotAt[sl.k] = sl end
    end
    local n = 0
    for k, p in ipairs(c.parts) do
        if not c.skip[k] then
            local use = p
            local sl = slotAt[k]
            if sl then
                for _, pi in ipairs(sl.pis) do
                    if D.pm[pi] then use = D.P[pi].part break end
                end
            end
            n = n + execPart(use, k)
        end
    end
    return n
end

---------------------------------------------------------------- screen
local PER = 6
local ROWH = 64
local Y0 = 130
local FILT = { "all", "on", "off", "none", "partial", "tool" }
local FNAME = { all = "All", on = "Enabled", off = "Disabled", none = "Not installed", partial = "Partial", tool = "Tools" }
local COL = {
    on = { .35, 1, .45, 1 },
    off = { 1, .7, .3, 1 },
    partial = { 1, .9, .3, 1 },
    none = { .72, .75, .8, 1 },
    tool = { .5, .82, 1, 1 },
}
local MAIN = { on = "Disable", off = "Enable", none = "Install" }
-- Internal runner/save/restore helpers are invoked through dedicated controls, not listed as clips.
local HIDDEN = { ["5"] = true, ["8.2"] = true, ["8.3"] = true, ["8.3.2"] = true }
-- Clips whose "number" appears here are pushed to the bottom of every filter (in order).
local DEPRIORITIZE = {
    ["0"] = true,
    ["5"] = true,
    ["8"] = true,
    ["8.2"] = true,
    ["8.3"] = true,
    ["8.3.2"] = true,
    ["8.4"] = true,
    ["8.5"] = true,
    ["8.6"] = true,
    ["11"] = true,
    ["11.2"] = true,
    ["18"] = true,
}

local function mkText(parent, x, y, size, str, w, left, col)
    local t = parent:AddChild(Text(UIFONT, size, ""))
    t:SetPosition(x, y)
    if w then
        pc(function() t:SetRegionSize(w, size + 16) end)
        if left then pc(function() t:SetHAlign(ANCHOR_LEFT) end) end
    end
    if col then
        pc(function() t:SetColour(col[1], col[2], col[3], col[4]) end)
    end
    t:SetString(str)
    return t
end

local function mkBtn(parent, x, y, w, h, str, fn, tint)
    local b = parent:AddChild(ImageButton("images/global.xml", "square.tex", "square.tex", "square.tex"))
    b:SetPosition(x, y)
    if b.image then
        b.image:ScaleToSize(w, h)
        b.image:SetTint(tint and tint[1] or .22, tint and tint[2] or .26, tint and tint[3] or .33, tint and tint[4] or 1)
    end
    local t = b:AddChild(Text(UIFONT, 23, ""))
    t:SetString(str)
    b:SetOnClick(fn)
    return b, t
end

local function mkBox(parent, x, y, w, h, r, g, b, a)
    local i = parent:AddChild(Image("images/global.xml", "square.tex"))
    i:SetPosition(x, y)
    i:ScaleToSize(w, h)
    i:SetTint(r, g, b, a)
    return i
end

local CS = Class(Screen, function(self)
    Screen._ctor(self, "MWTestCmdScreen")
    self.fi, self.top, self.rw = 1, 1, {}
    rawset(_G, "MW_CSS_INSTANCE", self)

    -- dim the world behind (lower MW_CSA to see more of the game)
    local fullbg = self:AddChild(Image("images/global.xml", "square.tex"))
    fullbg:SetVAnchor(ANCHOR_MIDDLE)
    fullbg:SetHAnchor(ANCHOR_MIDDLE)
    fullbg:ScaleToSize(4500, 2600)
    fullbg:SetTint(.03, .04, .06, DIM)

    -- Everything below is laid out on a 1280x720 canvas that the game scales to the screen
    -- (SCALEMODE_PROPORTIONAL), so it follows the resolution; only the aspect ratio can letterbox it.
    local r = self:AddChild(Widget("root"))
    self.root = r
    r:SetVAnchor(ANCHOR_MIDDLE)
    r:SetHAnchor(ANCHOR_MIDDLE)
    r:SetScaleMode(SCALEMODE_PROPORTIONAL)

    -- the card starts well below the top edge so the engine's pause text stays clear
    mkBox(r, 0, -45, 1236, 612, .30, .35, .44, 1)
    mkBox(r, 0, -45, 1224, 600, .10, .12, .16, .96)
    mkBox(r, 0, 220, 1224, 70, .14, .17, .23, 1)

    mkText(r, -335, 231, 28, "starvedSteve's Macro Manager", 500, true, { 1, .84, .45, 1 })
    mkText(r, -335, 203, 16, JSON_URL, 500, true, { .7, .76, .84, 1 })

    -- Individual filter chips (one tap each — no cycling)
    self.filtBtns = {}
    local filtLayout = {
        { "all", "All" }, { "on", "On" }, { "off", "Off" },
        { "none", "None" }, { "partial", "Part" }, { "tool", "Tools" },
    }
    local fW, fH, fGap = 78, 36, 5
    local fTotal = #filtLayout * fW + (#filtLayout - 1) * fGap
    local fX0 = -20 - fTotal / 2
    for i, pair in ipairs(filtLayout) do
        local key, lab = pair[1], pair[2]
        local fi = i
        local bx = fX0 + (i - 1) * (fW + fGap)
        local b, bt = mkBtn(r, bx, 220, fW, fH, lab, function()
            self.fi = fi
            self.top = 1
            self:Refresh()
        end, { .18, .22, .28, 1 })
        self.filtBtns[i] = { btn = b, text = bt, key = key }

        if b.SetFocusScale then b:SetFocusScale(1, 1, 1) end
        b.OnGainFocus = function() end
        b.OnLoseFocus = function() end
        b:SetScale(1)
    end

    mkBtn(r, 375, 220, 130, 48, "Run Macro", function()
        self:RunRunner()
    end, { .2, .34, .25, 1 })

    mkBtn(r, 515, 220, 130, 48, "Close", function()
        TheFrontEnd:PopScreen()
    end, { .42, .2, .22, 1 })

    -- scrollbar sits to the right of the rows
    local th = ROWH * PER - 6
    local ty = (Y0 + (Y0 - (PER - 1) * ROWH)) / 2
    self.track = mkBox(r, 590, ty, 10, th, .18, .21, .27, 1)
    self.thumb = mkBox(r, 590, ty, 10, 60, .55, .62, .75, 1)

    mkBtn(r, -170, -268, 140, 46, "Up", function() self:Scroll(-PER + 1) end)
    mkBtn(r, 170, -268, 140, 46, "Down", function() self:Scroll(PER - 1) end)
    mkBtn(r, 430, -268, 120, 46, "Button Placer", function() self:OpenMover() end, { .20, .34, .42, 1 })
    mkBtn(r, -530, -268, 130, 46, "Save Offline", function() self:SaveOffline() end, { .25, .30, .42, 1 })
    local _, mtxt = mkBtn(r, -385, -268, 130, 46, "...", function() self:ToggleMode() end, { .25, .30, .42, 1 })
    self.modeText = mtxt
    getP("mw_off_mode", function(m)
        self.localFirst = m ~= nil and m:sub(1, 1) == "1"
        self:ShowMode()
    end)
    self.pgt = mkText(r, 0, -268, 22, "", 300, nil, { .9, .92, .96, 1 })
    self.msg = mkText(r, 0, -318, 21, "Drag the list or scrollbar, use the wheel, or Up/Down.", 1180, nil, { 1, .88, .55, 1 })

    -- Touch scrolling. Touch coordinates are pixels, origin bottom-left (finger up = larger y).
    -- The 1280x720 canvas is scaled by min(W/1280, H/720) and centred, so that is where the bar really is.
    local S, dragging = {}, {}
    local W, H = TheSim:GetScreenSize()
    W, H = W or 1280, H or 720
    local scale = math.min(W / 1280, H / 720)
    local rowpx = math.max(1, ROWH * scale)
    local trackH = ROWH * PER - 6
    local trackY = (Y0 + (Y0 - (PER - 1) * ROWH)) / 2
    local trackX = W / 2 + 590 * scale
    local yTop = H / 2 + (trackY + trackH / 2) * scale
    local yBot = H / 2 + (trackY - trackH / 2) * scale
    local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
    local function onTrack(x, y)
        return math.abs(x - trackX) <= 45 * scale and y >= yBot - 20 * scale and y <= yTop + 20 * scale
    end
    local function setTop(v)
        local maxTop = math.max(1, #self:List() - PER + 1)
        v = clamp(math.floor(v + .5), 1, maxTop)
        if v ~= self.top then
            self.top = v
            self:Refresh()
        end
    end
    local function dragThumb(y)
        local maxTop = math.max(1, #self:List() - PER + 1)
        local frac = clamp((yTop - y) / math.max(1, yTop - yBot), 0, 1)
        setTop(1 + frac * (maxTop - 1))
    end
    local hasMove = type(TheInput.AddTouchMoveHandler) == "function"
    self.th = {
        TheInput:AddTouchStartHandler(function(i, x, y)
            S[i] = { x = x, y = y, top = self.top }
            if onTrack(x, y) then
                dragging[i] = true
                dragThumb(y)
            end
        end),
    }
    if hasMove then
        self.th[#self.th + 1] = TheInput:AddTouchMoveHandler(function(i, x, y)
            local s = S[i]
            if not s then return end
            if dragging[i] then
                dragThumb(y)
            elseif math.abs(y - s.y) > math.abs(x - s.x) then
                setTop(s.top + (y - s.y) / rowpx) -- finger up = later rows
            end
        end)
    end
    self.th[#self.th + 1] = TheInput:AddTouchEndHandler(function(i, x, y)
        local s = S[i]
        if s and not dragging[i] and not hasMove then
            local dy = y - s.y -- no move events on this build: scroll when the finger lifts
            if math.abs(dy) >= rowpx * .6 and math.abs(dy) > math.abs(x - s.x) then
                setTop(s.top + dy / rowpx)
            end
        end
        S[i], dragging[i] = nil, nil
    end)

    self:Refresh()
end)

function CS:Reload()
    self:Msg("Reloading command list...")
    getText(JSON_URL, "json", function(a, src)
        if not a then
            self:Msg("Reload failed: " .. tostring(src))
            return
        end
        local ok, j = pcall(function() return require("json").decode(a) end)
        if not ok or type(j) ~= "table" then
            self:Msg("Reload failed: " .. tostring(j))
            return
        end
        build(j)
        reindex()
        self.top = 1
        self:Refresh()
        self:Msg("Command list reloaded (" .. src .. ").")
    end)
end

function CS:ShowMode()
    pc(function() self.modeText:SetString(self.localFirst and "Local first" or "Online first") end)
end

function CS:ToggleMode()
    self.localFirst = not self.localFirst
    self:ShowMode()
    setP("mw_off_mode", self.localFirst and "1" or "0", function()
        if self.localFirst then
            local q = queueOpener()
            self:Msg("Offline copy is used first. " .. (q and "Console: open it, press up, run (local)." or "Could not add it to the console history; use MW_open_offline.txt."))
        else
            self:Msg("Network is tried first (falls back to the offline copy).")
        end
    end)
end

function CS:SaveOffline()
    if self.savingOff then return end
    self.savingOff = true
    saveAllOffline(function(m) self:Msg(m) end, function(ok, m)
        self.savingOff = false
        if ok and queueOpener() then m = m .. " Opener is in the console history (up-arrow, local)." end
        self:Msg(m)
    end)
end

function CS:OpenMover()
    if rawget(_G, "MW_BP_OPENING") then return end
    rawset(_G, "MW_BP_OPENING", true)
    self:Msg("Loading button placer...")
    local url = TEST_BASE:gsub("/+$", "") .. "/btnplacer.lua"
    getText(url, "bp", function(body, src)
        rawset(_G, "MW_BP_OPENING", false)
        if not body then
            self:Msg("Button placer failed to load: " .. tostring(src))
            return
        end
        local loader = rawget(_G, "loadstring")
        if type(loader) ~= "function" then
            self:Msg("Button placer: loadstring is unavailable.")
            return
        end
        local chunk, err = loader(body)
        if not chunk then
            self:Msg("Button placer compile error: " .. tostring(err))
            return
        end
        local hidden = {}
        local function hideOne(s)
            if not s or s == self then return end
            local n = tostring(s.name or "")
            if n:find("Console") or n:find("console") then
                pc(function() s:Hide() end)
                hidden[#hidden + 1] = s
            end
        end
        local fe = TheFrontEnd
        if fe then
            hideOne(fe:GetActiveScreen())
            local stack = fe.screenstack
            if type(stack) == "table" then
                for i = #stack, 1, -1 do
                    hideOne(stack[i])
                end
            end
        end
        rawset(_G, "MW_BP_HIDDEN_SCREENS", hidden)
        rawset(_G, "MW_BP_RETURN_SCREEN", self)
        self:Hide()
        local ran, runerr = pcall(chunk)
        if not ran then
            rawset(_G, "MW_BP_RETURN_SCREEN", nil)
            for _, s in ipairs(hidden) do pc(function() s:Show() end) end
            rawset(_G, "MW_BP_HIDDEN_SCREENS", nil)
            self:Show()
            self:Msg("Button placer error: " .. tostring(runerr))
        end
    end)
end

function CS:RunRunner()
    for _, c in ipairs(D.clips) do
        if c.num == "8.2" then
            local p = c.parts and c.parts[1]
            if p and p.text then
                self:Msg("Running 8.2 macro runner...")
                execPart(p, "8.2")
                return
            end
        end
    end
    self:Msg("Runner 8.2 was not found in the loaded command list.")
end

function CS:Msg(m)
    self.msg:SetString(tostring(m or ""))
end

function CS:List()
    local f = FILT[self.fi]
    local normal, deprio = {}, {}
    for _, c in ipairs(D.clips) do
        local s, ch, a, b = status(c)
        if not HIDDEN[c.num] and (f == "all" or s == f) then
            local bucket = DEPRIORITIZE[c.num] and deprio or normal
            bucket[#bucket + 1] = { t = "c", c = c, s = s, ch = ch, a = a, b = b }
            for _, x in ipairs(c.extras) do
                bucket[#bucket + 1] = { t = "x", c = c, x = x }
            end
        end
    end
    for _, item in ipairs(deprio) do
        normal[#normal + 1] = item
    end
    return normal
end

function CS:Scroll(n)
    self.top = self.top + n
    self:Refresh()
end

function CS:Refresh()
    for _, w in ipairs(self.rw) do
        pc(function() w:Kill() end)
    end
    self.rw = {}

    local L = self:List()
    local maxtop = math.max(1, #L - PER + 1)
    if self.top > maxtop then self.top = maxtop end
    if self.top < 1 then self.top = 1 end

    for i = 1, PER do
        local e = L[self.top + i - 1]
        if e then
            if e.t == "c" then self:Row(i, e) else self:XRow(i, e) end
        end
    end

    local last = math.min(#L, self.top + PER - 1)
    self.pgt:SetString((#L == 0 and "0" or (self.top .. "-" .. last)) .. " of " .. #L)
    if self.filtBtns then
        for i, fb in ipairs(self.filtBtns) do
            local on = (i == self.fi)
            if fb.btn and fb.btn.image then
                pc(function()
                    fb.btn.image:SetTint(on and .30 or .18, on and .45 or .22, on and .28 or .28, 1)
                end)
            end
            if fb.text then
                pc(function()
                    fb.text:SetColour(on and 1 or .75, on and 1 or .78, on and .85 or .82, 1)
                end)
            end
        end
    end

    local th = ROWH * PER - 6
    local ty = (Y0 + (Y0 - (PER - 1) * ROWH)) / 2
    local h = math.max(30, th * math.min(1, PER / math.max(1, #L)))
    local frac = maxtop > 1 and (self.top - 1) / (maxtop - 1) or 0
    pc(function() self.thumb:ScaleToSize(10, h) end)
    pc(function() self.thumb:SetPosition(590, ty + th / 2 - h / 2 - frac * (th - h)) end)
end

-- shared columns: label | status | main button | Run   (all clear of the scrollbar at x=590)
local function rowButtons(self, y, mainLabel, mainFn, runFn)
    local rw = self.rw
    local b1 = mkBtn(self.root, 345, y, 150, 48, mainLabel or "-", mainFn)
    if not mainLabel then
        pc(function() b1:Disable() end)
        if b1.image then b1.image:SetTint(.12, .12, .14, 1) end
    end
    rw[#rw + 1] = b1
    local b2, t2
    b2, t2 = mkBtn(self.root, 490, y, 100, 48, "Run", function() runFn(t2) end, { .22, .36, .28, 1 })
    rw[#rw + 1] = b2
end

function CS:Row(i, e)
    local c, s, ch, a, b = e.c, e.s, e.ch, e.a, e.b
    local y = Y0 - (i - 1) * ROWH
    local r, rw = self.root, self.rw

    rw[#rw + 1] = mkBox(r, -17, y, 1140, 58, .16, .19, .25, .95)
    local title = withHostTag(c.num .. "  " .. c.label, c.needsHost)
    rw[#rw + 1] = mkText(r, -229, y, 24, title:sub(1, 56), 690, true, { .95, .96, .98, 1 })

    local lab = s == "on" and (ch > 0 and "enabled (edited)" or "enabled")
        or s == "off" and "disabled"
        or s == "none" and "not installed"
        or s == "partial" and ("partial " .. a .. "/" .. b)
        or "tool"
    rw[#rw + 1] = mkText(r, 150, y, 21, lab, 200, nil, COL[s] or { .8, .8, .8, 1 })

    local main = MAIN[s]
    if s == "partial" then
        local anyoff = false
        for _, pi in ipairs(c.pis) do
            if D.po[pi] then anyoff = true end
        end
        main = (a > 0 and not anyoff) and "Add missing" or nil
    end
    rowButtons(self, y, main, function() self:Do(c) end, function(t) self:Run(c, t) end)
end

-- sub-row for an Alternative / Remove / Optional part
function CS:XRow(i, e)
    local c, x = e.c, e.x
    local y = Y0 - (i - 1) * ROWH
    local r, rw = self.root, self.rw
    local on, off = false, false
    if x.pi then
        on = D.pm[x.pi] and true or false
        off = (not on) and D.po[x.pi] and true or false
    end

    rw[#rw + 1] = mkBox(r, -17, y, 1140, 58, .12, .15, .20, .95)
    local xtitle = withHostTag("> " .. tostring(x.p.label or x.kind), partNeedsHost(x.p))
    rw[#rw + 1] = mkText(r, -205, y, 22, xtitle:sub(1, 60), 640, true, { .82, .86, .92, 1 })

    local lab, col, main
    if x.kind == "alternative" and x.pi then
        if on then lab, col, main = "active", COL.on, "Use base"
        elseif off then lab, col, main = "disabled", COL.off, "Use"
        else lab, col, main = "alternative", COL.none, "Use" end
    elseif x.kind == "optional" and x.pi then
        if on then lab, col, main = "optional: on", COL.on, "Disable"
        elseif off then lab, col, main = "optional: off", COL.off, "Enable"
        else lab, col, main = "optional", COL.none, "Install" end
    else
        lab, col, main = "one-shot", COL.tool, nil
    end
    rw[#rw + 1] = mkText(r, 150, y, 21, lab, 200, nil, col)
    rowButtons(self, y, main, function() self:DoX(c, x) end, function(t) self:RunX(c, x, t) end)
end

function CS:Do(c)
    local s = status(c)
    if s == "none" or s == "partial" then
        self:Msg("Added " .. install(c) .. " line(s). Tap Run to apply now.")
    elseif s == "on" then
        self:Msg("Disabled " .. disablePis(c, c.pis) .. " line(s). Running code stays active until restart.")
    elseif s == "off" then
        self:Msg("Enabled " .. enablePis(c, c.pis) .. " line(s). Tap Run to apply now.")
    end
    self:Refresh()
end

function CS:DoX(c, x)
    if x.kind == "alternative" and x.pi then
        if D.pm[x.pi] then
            useMember(c, x.slot, x.slot.pis[1])
            self:Msg("Back to the first option. Tap Run to apply now.")
        elseif useMember(c, x.slot, x.pi) then
            self:Msg("Now using: " .. tostring(x.p.label):sub(1, 50) .. ". Tap Run to apply now.")
        end
    elseif x.kind == "optional" and x.pi then
        if D.pm[x.pi] then
            self:Msg("Disabled " .. disablePis(c, { x.pi }) .. " line(s).")
        elseif D.po[x.pi] then
            self:Msg("Enabled " .. enablePis(c, { x.pi }) .. " line(s). Tap Run to apply now.")
        else
            installPart(c, x.pi)
            self:Msg("Added the optional part. Tap Run to apply now.")
        end
    end
    self:Refresh()
end

function CS:Run(c, t)
    if status(c) == "tool" and self.armed ~= c then
        self.armed = c
        if t then pc(function() t:SetString("Sure?") end) end
        self.inst:DoTaskInTime(3, function()
            if self.armed == c then
                self.armed = nil
                if t then pc(function() t:SetString("Run") end) end
            end
        end)
        return
    end
    self.armed = nil
    self:Msg("Ran " .. run(c) .. " part(s) of " .. c.num)
    if t then pc(function() t:SetString("Run") end) end
end

function CS:RunX(c, x, t)
    self:Msg("Ran " .. execPart(x.p, x.k) .. " part: " .. tostring(x.p.label):sub(1, 50))
end

function CS:OnControl(control, down)
    if CS._base.OnControl(self, control, down) then return true end
    if not down and control == CONTROL_CANCEL then
        TheFrontEnd:PopScreen()
        return true
    end
    local sb, sf = rawget(_G, "CONTROL_SCROLLBACK"), rawget(_G, "CONTROL_SCROLLFWD")
    if down and sb and control == sb then self:Scroll(-1) return true end
    if down and sf and control == sf then self:Scroll(1) return true end
end

function CS:OnDestroy()
    if rawget(_G, "MW_CSS_INSTANCE") == self then
        rawset(_G, "MW_CSS_INSTANCE", nil)
        rawset(_G, "MW_CSS_OPENING", false)
    end
    for _, h in ipairs(self.th or {}) do
        pc(function() h:Remove() end)
    end
    if CS._base.OnDestroy then CS._base.OnDestroy(self) end
end

---------------------------------------------------------------- open
local function open()
    if rawget(_G, "MW_CSS_OPENING") then return end
    rawset(_G, "MW_CSS_OPENING", true)
    TheSim:GetPersistentString("mw_macro", function(ok1, m)
        TheSim:GetPersistentString("mw_macro_off", function(ok2, o)
            getText(JSON_URL, "json", function(a, src)
                if not a then
                    rawset(_G, "MW_CSS_OPENING", false)
                    say("test commands: " .. tostring(src), false)
                    return
                end
                local ok, j = pcall(function() return require("json").decode(a) end)
                if not ok or type(j) ~= "table" then
                    rawset(_G, "MW_CSS_OPENING", false)
                    say("test commands json: " .. tostring(j))
                    return
                end
                build(j)
                D.orig = ok1 and m or ""
                D.macro, D.off, D.bak = split(ok1 and m), split(ok2 and o), false
                reindex()
                local ok3, e = pcall(function() TheFrontEnd:PushScreen(CS()) end)
                if not ok3 then
                    rawset(_G, "MW_CSS_OPENING", false)
                    rawset(_G, "MW_CSS_INSTANCE", nil)
                    say("test commands screen: " .. tostring(e))
                end
            end)
        end)
    end)
end

open()