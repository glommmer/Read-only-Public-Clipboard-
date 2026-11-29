-- commandscreen.lua : in-game manager for the MW macro (mw_macro).
-- Reads your published contents.json, compares it with the saved macro and lets you
-- install / disable / enable / run each clip. Own code; only requires the game's widgets.
-- Load with:  MW_L("https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/main/commandscreen.lua")

local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local Image = require "widgets/image"
local ImageButton = require "widgets/imagebutton"

local URL = "https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/main/contents.json"
local NL = string.char(10)

local function say(m, q)
    local f = rawget(_G, "MW_P")
    if f then f(m, q) else print(tostring(m)) end
end

local function split(s)
    local t = {}
    if s then for l in s:gmatch("[^" .. NL .. "]+") do t[#t + 1] = l end end
    return t
end

---------------------------------------------------------------- data layer
local D = {}
local function key(l) return l:sub(2) end

-- a part is managed (saved in mw_macro) when it ends with --M and is not a --RUN one-shot
local function savedLine(p)
    local t = p.text
    if not t:find("--M", 1, true) or t:find("--RUN", 1, true) then return nil end
    local tag = t:match("%-%-M:([%w_,]+)%s*$")
    return (p.mode == "remote" and "R" or "L") .. (tag and ("@" .. tag .. "|") or "") .. t
end

local function build(list)
    local clips, idx = {}, {}
    for i, e in ipairs(list) do
        local c = { i = i, num = tostring(e.number), label = tostring(e.label), parts = e.parts or {}, ml = {} }
        for _, p in ipairs(c.parts) do
            local l = savedLine(p)
            if l then
                c.ml[#c.ml + 1] = l
                if not idx[key(l)] then idx[key(l)] = i end
            end
        end
        clips[i] = c
    end
    return clips, idx
end

local function reindex()
    D.mk, D.ok = {}, {}
    for _, l in ipairs(D.macro) do D.mk[key(l)] = true end
    for _, l in ipairs(D.off) do D.ok[key(l)] = true end
end

local function status(c)
    local n = #c.ml
    if n == 0 then return "tool" end
    local on, off = 0, 0
    for _, l in ipairs(c.ml) do
        local k = key(l)
        if D.mk[k] then on = on + 1 elseif D.ok[k] then off = off + 1 end
    end
    if on == n then return "on" end
    if off == n then return "off" end
    if on + off == 0 then return "none" end
    return "edited"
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
    for i, l in ipairs(D.macro) do
        local x = D.IDX[key(l)]
        if x and x <= ci then best = i end
    end
    table.insert(D.macro, best + 1, line)
end

local function moveOut(list, keys)
    local ks, moved, rest = {}, {}, {}
    for _, l in ipairs(keys) do ks[key(l)] = true end
    for _, l in ipairs(list) do
        if ks[key(l)] then moved[#moved + 1] = l else rest[#rest + 1] = l end
    end
    return moved, rest
end

local function install(c)
    for _, l in ipairs(c.ml) do
        if not D.mk[key(l)] then insertLine(l, c.i) D.mk[key(l)] = true end
    end
    save() reindex()
end

local function disable(c)
    local moved
    moved, D.macro = moveOut(D.macro, c.ml)
    for _, l in ipairs(moved) do D.off[#D.off + 1] = l end
    save() reindex()
end

local function enable(c)
    local moved
    moved, D.off = moveOut(D.off, c.ml)
    for _, l in ipairs(moved) do insertLine(l, c.i) end
    save() reindex()
end

-- same rule as your saved-macro runner: character tags are respected
local function run(c)
    local me = "," .. tostring(ThePlayer and ThePlayer.prefab) .. ","
    local n = 0
    for _, p in ipairs(c.parts) do
        local t = p.text
        local tag = t:match("%-%-M:([%w_,]+)%s*$")
        if not tag or ("," .. tag .. ","):find(me, 1, true) then
            n = n + 1
            local ok, e = pcall(function()
                if p.mode == "remote" then
                    local x, _, z = TheSim:ProjectScreenPos(TheSim:GetPosition())
                    TheNet:SendRemoteExecute(t, x, z)
                else
                    ExecuteConsoleCommand(t)
                end
            end)
            if not ok then say("part " .. n .. ": " .. tostring(e)) end
        end
    end
    return n
end

---------------------------------------------------------------- screen
local PER = 7
local FILT = { "all", "on", "off", "none", "edited", "tool" }
local FNAME = { all = "All", on = "Enabled", off = "Disabled", none = "Not installed", edited = "Edited", tool = "Tools" }
local SLAB = { on = "enabled", off = "disabled", edited = "edited", none = "not installed", tool = "tool" }
local COL = { on = { .4, 1, .4, 1 }, off = { 1, .7, .3, 1 }, edited = { 1, .9, .3, 1 }, none = { .7, .7, .7, 1 }, tool = { .5, .8, 1, 1 } }
local MAIN = { on = "Disable", off = "Enable", none = "Install" }

local function pc(f, ...) local ok = pcall(f, ...) return ok end

local function mkText(parent, x, y, size, str, w, left)
    local t = parent:AddChild(Text(UIFONT, size, ""))
    t:SetPosition(x, y)
    if w then
        pc(function() t:SetRegionSize(w, size + 14) end)
        if left then pc(function() t:SetHAlign(ANCHOR_LEFT) end) end
    end
    t:SetString(str)
    return t
end

local function mkBtn(parent, x, y, w, h, str, fn)
    local b = parent:AddChild(ImageButton("images/global.xml", "square.tex", "square.tex", "square.tex"))
    b:SetPosition(x, y)
    b.image:ScaleToSize(w, h)
    b.image:SetTint(.25, .28, .35, 1)
    local t = b:AddChild(Text(UIFONT, 24, ""))
    t:SetString(str)
    b:SetOnClick(fn)
    return b, t
end

local CS = Class(Screen, function(self)
    Screen._ctor(self, "MWCmdScreen")
    self.fi, self.pg, self.rw = 1, 1, {}
    local r = self:AddChild(Widget("root"))
    self.root = r
    r:SetVAnchor(ANCHOR_MIDDLE)
    r:SetHAnchor(ANCHOR_MIDDLE)
    r:SetScaleMode(SCALEMODE_PROPORTIONAL)
    local bg = r:AddChild(Image("images/global.xml", "square.tex"))
    bg:ScaleToSize(2600, 1500)
    bg:SetTint(0, 0, 0, .92)
    mkText(r, 0, 325, 36, "Commands")
    self.flt, self.fltt = mkBtn(r, -470, 325, 230, 52, "", function() self.fi = self.fi % #FILT + 1 self.pg = 1 self:Refresh() end)
    mkBtn(r, 540, 325, 140, 52, "Close", function() TheFrontEnd:PopScreen() end)
    mkBtn(r, -300, -250, 150, 52, "Prev", function() self.pg = self.pg - 1 self:Refresh() end)
    mkBtn(r, 300, -250, 150, 52, "Next", function() self.pg = self.pg + 1 self:Refresh() end)
    self.pgt = mkText(r, 0, -250, 26, "")
    self.msg = mkText(r, 0, -310, 22, "", 1200)
    self:Refresh()
end)

function CS:Msg(m) self.msg:SetString(m) end

function CS:Refresh()
    for _, w in ipairs(self.rw) do w:Kill() end
    self.rw = {}
    local f, L = FILT[self.fi], {}
    for _, c in ipairs(D.clips) do
        local s = status(c)
        if f == "all" or s == f then L[#L + 1] = { c, s } end
    end
    local mx = math.max(1, math.ceil(#L / PER))
    if self.pg > mx then self.pg = mx end
    if self.pg < 1 then self.pg = 1 end
    for i = 1, PER do
        local e = L[(self.pg - 1) * PER + i]
        if e then self:Row(i, e[1], e[2]) end
    end
    self.pgt:SetString(self.pg .. "/" .. mx .. "  (" .. #L .. ")")
    self.fltt:SetString(FNAME[f])
end

function CS:Row(i, c, s)
    local y = 250 - (i - 1) * 70
    local r, rw = self.root, self.rw
    rw[#rw + 1] = mkText(r, -250, y, 26, c.num .. "  " .. c.label:sub(1, 44), 700, true)
    local st = mkText(r, 190, y, 24, SLAB[s])
    pc(function() st:SetColour(COL[s][1], COL[s][2], COL[s][3], COL[s][4]) end)
    rw[#rw + 1] = st
    local main = MAIN[s]
    local b1 = mkBtn(r, 395, y, 150, 52, main or "-", function() self:Do(c) end)
    if not main then pc(function() b1:Disable() end) pc(function() b1.image:SetTint(.12, .12, .12, 1) end) end
    rw[#rw + 1] = b1
    local b2, t2 = mkBtn(r, 545, y, 110, 52, "Run", function() self:Run(c, t2) end)
    rw[#rw + 1] = b2
end

function CS:Do(c)
    local s = status(c)
    if s == "none" then
        install(c) self:Msg("Installed " .. #c.ml .. " line(s). Tap Run to apply now, or restart.")
    elseif s == "on" then
        disable(c) self:Msg("Disabled. Code already running stays active until a restart.")
    elseif s == "off" then
        enable(c) self:Msg("Enabled. Tap Run to apply now, or restart.")
    end
    self:Refresh()
end

function CS:Run(c, t)
    -- clips with nothing to save are one-shot tools (reset, overwrite, delete...): confirm first
    if status(c) == "tool" and self.armed ~= c then
        self.armed = c
        t:SetString("Sure?")
        self.inst:DoTaskInTime(3, function()
            if self.armed == c then self.armed = nil pc(function() t:SetString("Run") end) end
        end)
        return
    end
    self.armed = nil
    self:Msg("Ran " .. run(c) .. " part(s) of " .. c.num)
    pc(function() t:SetString("Run") end)
end

---------------------------------------------------------------- open
local function open()
    TheSim:GetPersistentString("mw_macro", function(ok1, m)
        TheSim:GetPersistentString("mw_macro_off", function(ok2, o)
            TheSim:QueryServer(URL, function(a, b)
                if not (a and b) then say("commands: fetch failed", false) return end
                local ok, j = pcall(function() return require("json").decode(a) end)
                if not ok or type(j) ~= "table" then say("commands json: " .. tostring(j)) return end
                D.clips, D.IDX = build(j)
                D.orig = ok1 and m or ""
                D.macro, D.off, D.bak = split(ok1 and m), split(ok2 and o), false
                reindex()
                local ok3, e = pcall(function() TheFrontEnd:PushScreen(CS()) end)
                if not ok3 then say("commands screen: " .. tostring(e)) end
            end, "GET")
        end)
    end)
end

open()
