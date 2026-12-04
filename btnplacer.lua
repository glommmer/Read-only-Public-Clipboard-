-- btnplacer.lua : nudge tool for custom HUD buttons on ThePlayer / HUD.controls.
-- Save → mw_bp_pos + inject apply snippet into mw_macro.
-- Refresh → reset CURRENT button to its last saved position (tracers stay).

if rawget(_G, "MW_BP_SCREEN") then return end

local Screen = require "widgets/screen"
local Widget = require "widgets/widget"
local Text = require "widgets/text"
local Image = require "widgets/image"
local ImageButton = require "widgets/imagebutton"

local function _pc(f, ...)
    local ok, res = pcall(f, ...)
    return ok and res or nil
end
local TEMPLATES = _pc(function() return require "widgets/redux/templates" end)
local UICOLOURS = rawget(_G, "UICOLOURS") or {
    GOLD = {1, .8, .2, 1},
    GOLD_SELECTED = {1, .84, .3, 1},
    GOLD_UNIMPORTANT = {.8, .7, .5, 1},
    WHITE = {1, 1, 1, 1},
}
local HEADERFONT = rawget(_G, "HEADERFONT") or UIFONT
local CHATFONT = rawget(_G, "CHATFONT") or UIFONT

local STEPS = { 1, 5, 10, 25, 50 }
local POS_KEY = "mw_bp_pos"
local SCALE_KEY = "mw_bp_mult" -- per-button size MULTIPLIERS (label=mult of the button's own scale), apart from positions
local NL = string.char(10)
local ORANGE = { 1, .55, .12, 1 }
local APPLY_MARK = "MW_BP_APPLY_V" -- present in the one-line apply snippet; also how an existing copy is recognised
-- Anything that belongs to the apply snippet, including the broken fragments older versions left behind
local APPLY_OLD = { "mw_bp_apply", "MW_BP_APPLY_V", "MW_BP_CHATHOOK" }
local APPLY_OLD_HEAD = 'LTheSim:GetPersistentString("mw_bp_pos",function(ok,s)local t={}if ok and s then'

local APPLY_SNIPPET = 'Lrawset(_G,"MW_BP_APPLY_V",6) TheSim:GetPersistentString("mw_bp_mult",function(o0,s0)local t0={}if o0 and s0 then for l in s0:gmatch("[^\\n]+") do local k,v=l:match("^([^=]+)=([%d%.]+)$") if k then t0[k]=tonumber(v) end end end rawset(_G,"MW_BP_SCALE",t0) end) TheSim:GetPersistentString("mw_bp_pos",function(ok,s)local t={}if ok and s then for line in s:gmatch("[^\\n]+") do local k,x,y=line:match("^([^=]+)=([%-%d%.]+),([%-%d%.]+)$") if k then t[k]={x=tonumber(x),y=tonumber(y)} end end end rawset(_G,"MW_BP_POS",t) local function isW(v) return v and type(v.SetPosition)=="function" and type(v.GetPosition)=="function" and v.parent end local function try(label,w) local o=(rawget(_G,"MW_BP_POS") or t)[label] local sc=(rawget(_G,"MW_BP_SCALE") or {})[label] if (o or sc) and isW(w) then if sc then pcall(function() local b=w.MW_bs if not b then b=(type(w.normal_scale)=="table" and w.normal_scale[1]) or w:GetScale().x w.MW_bs=b end local v=b*sc if type(w.normal_scale)=="table" then local fr=1 if type(w.focus_scale)=="table" and w.normal_scale[1]~=0 then fr=w.focus_scale[1]/w.normal_scale[1] end w.normal_scale={v,v,v} if type(w.focus_scale)=="table" then w.focus_scale={v*fr,v*fr,v*fr} end end w:SetScale(v,v,v) end) end if o then pcall(function() w:SetPosition(o.x,o.y) end) end return true end end local function applyHUD() local P,n=ThePlayer,0 if not P then return 0 end for k,v in pairs(P) do if type(k)=="string" and k:sub(1,1)=="_" then if try(k,v) then n=n+1 end if type(v)=="table" and not isW(v) then for i,c in pairs(v) do if try(k.."["..tostring(i).."]",c) then n=n+1 end end end end end local C=P.HUD and P.HUD.controls if C then for _,k in ipairs{"MW_cb","hpb","ab","ab1","ab2","bl","bm","mm"} do if try("C."..k,C[k]) then n=n+1 end end if C.mm and try("C.mm",C.mm) then n=n+1 end local rr=C.right_root if rr and try("C.right_root.tt",rr.tt) then n=n+1 end end return n end applyHUD() local P=ThePlayer if P then P:DoTaskInTime(.4,applyHUD) P:DoTaskInTime(1.2,applyHUD) end local function applyChat(s) if not s then return end local function txt(n) local a if n.GetText then pcall(function() a=n:GetText() end) end if a and a~="" then return tostring(a) end local cnt,t=0,"" if n.children then for c in pairs(n.children) do cnt=cnt+1 local b if c.GetString then pcall(function() b=c:GetString() end) end if not b and c.GetText then pcall(function() b=c:GetText() end) end if b and b~="" and t=="" then t=tostring(b) end end end if cnt<=2 then return t end return "" end local PR={[s]=true} for _,k in ipairs({"root","screen_root","chat_queue_root","networkchatqueue","chat_edit"}) do if s[k] then PR[s[k]]=true end end local function place(label,w) if not PR[w] then try(label,w) end end if s.MW_bb then place("Chat.Fig",s.MW_bb) end for k,v in pairs(s) do if type(k)=="string" and k:sub(1,2)=="MW" and k~="MW_O" and k~="MW_BP_O" then place("Chat."..k,v) end end local function walk(n,d) if not n or d>14 then return end if isW(n) then local tx=txt(n) if tx:match("^Day%s*$") then place("Chat.Day",n) end if tx:lower():match("^close%s*$") then place("Chat.Close",n) end end if n.children then for c in pairs(n.children) do walk(c,d+1) end end end walk(s.root or s,0) end if not rawget(_G,"MW_BP_CHATHOOK") then local ok,CS=pcall(function() return require("screens/chatinputscreen") end) if ok and CS then rawset(_G,"MW_BP_CHATHOOK",true) CS.MW_BP_O=CS.MW_BP_O or CS._ctor CS._ctor=function(s,...) CS.MW_BP_O(s,...) local f=function() TheSim:GetPersistentString("mw_bp_pos",function(ok2,s2) if ok2 and s2 then local t2={} for line in s2:gmatch("[^\\n]+") do local k,x,y=line:match("^([^=]+)=([%-%d%.]+),([%-%d%.]+)$") if k then t2[k]={x=tonumber(x),y=tonumber(y)} end end rawset(_G,"MW_BP_POS",t2) end applyChat(s) end) end if s.inst then s.inst:DoTaskInTime(0,f) s.inst:DoTaskInTime(.2,f) s.inst:DoTaskInTime(.6,f) s.inst:DoTaskInTime(1.5,f) end end end end end) --M'


-- Human labels (command-ish names) while still showing the real key.
local PRETTY = {
    ["_qb"] = "Quick Swap",
    ["_ar"] = "Auto-Run Hold",
    ["_rot[1]"] = "Rotate Camera <",
    ["_rot[2]"] = "Rotate Camera >",
    ["_mw[1]"] = "Transfer: Chest",
    ["_mw[2]"] = "Transfer: Cookpot",
    ["_mb"] = "Mount HP Badge",
    ["_aq"] = "Action Queue (fertilize)",
    ["C.MW_cb"] = "One-Tap Console",
    ["C.ab"] = "Spellbook / Ability",
    ["C.ab1"] = "Wanda: Heal Watch",
    ["C.ab2"] = "Wanda: Warp Watch",
    ["C.bl"] = "Blink / Staff Aim",
    ["C.bm"] = "Blink Marker",
    ["C.hpb"] = "HP Bars Root",
    ["C.right_root.tt"] = "Temperature Readout",
    ["C.mm"] = "Minimap (group)",
}

-- Keys that are intentionally near-invisible in normal play
local ALWAYS_INVIS = {
    ["C.MW_cb"] = true,
}

-- Only these roots are considered "HUD buttons worth moving"
local ALLOW_PREFIX = {
    _qb = true, _ar = true, _rot = true, _mw = true, _mb = true, _aq = true,
}
local ALLOW_C = {
    MW_cb = true, ab = true, ab1 = true, ab2 = true, bl = true, bm = true,
    hpb = true, mm = true,
}

local function safe(f, ...)
    local ok, a, b, c = pcall(f, ...)
    if ok then return a, b, c end
end

local function prettyName(label)
    local p = PRETTY[label]
    if p then return p .. "  ·  " .. label end
    -- _rot[1] style already covered; try base key
    local base = label:match("^(_%w+)")
    if base and PRETTY[base] then return PRETTY[base] .. "  ·  " .. label end
    return label
end

---------------------------------------------------------------- positions
local function parsePos(s)
    local t = {}
    if type(s) ~= "string" or s == "" then return t end
    for line in s:gmatch("[^\n]+") do
        local k, x, y = line:match("^([^=]+)=([%-%d%.]+),([%-%d%.]+)$")
        if k then t[k] = { x = tonumber(x), y = tonumber(y) } end
    end
    return t
end

local function loadPos(onDone)
    TheSim:GetPersistentString(POS_KEY, function(ok, s)
        local t = (ok and s) and parsePos(s) or {}
        rawset(_G, "MW_BP_POS", t)
        if onDone then onDone(t) end
    end)
    if not rawget(_G, "MW_BP_POS") then rawset(_G, "MW_BP_POS", {}) end
end

local function savePos(t)
    local lines = {}
    for k, v in pairs(t) do
        if v and v.x and v.y then
            lines[#lines + 1] = string.format("%s=%.3f,%.3f", k, v.x, v.y)
        end
    end
    table.sort(lines)
    TheSim:SetPersistentString(POS_KEY, table.concat(lines, "\n"), false)
    rawset(_G, "MW_BP_POS", t)
end

rawset(_G, "MW_Pos", function(key, dx, dy)
    local o = rawget(_G, "MW_BP_POS")
    o = o and o[key]
    if o and o.x and o.y then return o.x, o.y end
    return dx, dy
end)

---------------------------------------------------------------- sizes (scale overrides)
local function parseScale(s)
    local t = {}
    if type(s) ~= "string" or s == "" then return t end
    for line in s:gmatch("[^\n]+") do
        local k, v = line:match("^([^=]+)=([%d%.]+)$")
        if k and tonumber(v) then t[k] = tonumber(v) end
    end
    return t
end

local function saveScale(t)
    local lines = {}
    for k, v in pairs(t) do
        if type(v) == "number" and v > 0 then lines[#lines + 1] = string.format("%s=%.3f", k, v) end
    end
    table.sort(lines)
    TheSim:SetPersistentString(SCALE_KEY, table.concat(lines, "\n"), false)
    rawset(_G, "MW_BP_SCALE", t)
end

local function loadScale(onDone)
    TheSim:GetPersistentString(SCALE_KEY, function(ok, s)
        local t = (ok and s) and parseScale(s) or {}
        rawset(_G, "MW_BP_SCALE", t)
        if onDone then onDone(t) end
    end)
    if not rawget(_G, "MW_BP_SCALE") then rawset(_G, "MW_BP_SCALE", {}) end
end

local function scaleOf(w)
    local sc = safe(function() return w:GetScale() end)
    return sc and sc.x or nil
end

-- The button's own size, recorded ONCE PER WIDGET (a rebuilt widget gets a fresh one). ImageButtons grow on
-- focus, so their real base is normal_scale, not the live scale (that was the "bigger on every save" bug).
local function baseOf(label, w)
    if not w.MW_bs then
        local ns = type(w.normal_scale) == "table" and w.normal_scale[1] or nil
        w.MW_bs = ns or scaleOf(w) or 1
    end
    return w.MW_bs
end

-- SetScale that also survives the button's focus/unfocus scale reset
local function setScaleOn(w, v)
    if type(w.normal_scale) == "table" then
        local fr = 1
        if type(w.focus_scale) == "table" and w.normal_scale[1] ~= 0 then fr = w.focus_scale[1] / w.normal_scale[1] end
        w.normal_scale = { v, v, v }
        if type(w.focus_scale) == "table" then w.focus_scale = { v * fr, v * fr, v * fr } end
    end
    w:SetScale(v, v, v)
end

local function applyScaleTo(label, w)
    local t = rawget(_G, "MW_BP_SCALE")
    local m = t and t[label]
    if m and w and w.SetScale then
        local base = baseOf(label, w)
        w.MW_mult = m
        return pcall(function() setScaleOn(w, base * m) end)
    end
    return false
end

---------------------------------------------------------------- widget filters
local function isWidget(v)
    if v == nil then return false end
    local ok, set, get, parent = pcall(function()
        return v.SetPosition, v.GetPosition, v.parent
    end)
    if not ok or type(set) ~= "function" or type(get) ~= "function" or parent == nil then
        return false
    end
    if v.inst and v.inst.IsValid and not v.inst:IsValid() then return false end
    local p = safe(function() return v:GetPosition() end)
    return p ~= nil and p.x ~= nil and p.y ~= nil
end

-- Looks like something the player can see/tap (not a bare data table or empty root)
local function isButtonLike(w)
    if not isWidget(w) then return false end
    -- ImageButton or anything with a tintable image
    if w.image and w.image.SetTint then return true end
    if w.bg and w.bg.SetTint then return true end
    -- text readout
    if w.SetString or (w.GetString and w.SetColour) then return true end
    -- badge-style
    if w.num or w.anim then return true end
    -- has visible children with images
    local kids = w.children
    if type(kids) == "table" then
        for c in pairs(kids) do
            if c and c.image and c.image.SetTint then return true end
            if c and c.SetTint then return true end
        end
    end
    return false
end

local function underChatOrConsole(w)
    local guard, p = 0, w
    while p and guard < 24 do
        guard = guard + 1
        local n = tostring(p.name or ""):lower()
        if n:find("chat", 1, true) or n:find("console", 1, true) then return true end
        if n == "mwbuttonplacer" then return true end
        p = p.parent
    end
    return false
end

local function allowedLabel(label)
    if label:sub(1, 5) == "Chat." or label:sub(1, 4) == "Chat" then return true end
    if label:sub(1, 2) == "C." then
        local rest = label:sub(3)
        if ALLOW_C[rest] then return true end
        if rest == "mm" then return true end
        -- temperature only — not the farm 9x9 grid
        if rest == "right_root.tt" then return true end
        return false
    end
    local base = label:match("^(_%w+)") or label
    return ALLOW_PREFIX[base] == true
end

local function collect(opts)
    opts = opts or {}
    local includeChat = opts.includeChat
    local P = rawget(_G, "ThePlayer")
    local out, seen = {}, {}

    local function add(label, v, force)
        if seen[v] or not isWidget(v) then return end
        if not force then
            if not allowedLabel(label) then return end
            if underChatOrConsole(v) then return end
            if not isButtonLike(v) and not ALWAYS_INVIS[label] then return end
        end
        seen[v] = true
        out[#out + 1] = { label = label, widget = v }
    end

    ------------------------------------------------------------------ chat-only mode
    if includeChat then
        local fe = TheFrontEnd
        local stack = fe and fe.screenstack
        if type(stack) == "table" then
            for si = 1, #stack do
                local s = stack[si]
                local sn = tostring(s and s.name or ""):lower()
                if s and sn:find("chat", 1, true) then
                -- Fig toggle stored on the screen instance
                if s.MW_bb and isWidget(s.MW_bb) then
                    PRETTY["Chat.Fig"] = "Fig Tree Toggle"
                    add("Chat.Fig", s.MW_bb, true)
                end
                -- Any MW_* widget fields on the chat screen
                for k, v in pairs(s) do
                    if type(k) == "string" and k:sub(1, 2) == "MW" and k ~= "MW_O" and isWidget(v) then
                        local lab = "Chat." .. k
                        PRETTY[lab] = PRETTY[lab] or ("Chat " .. k)
                        add(lab, v, true)
                    end
                end

                local function widgetText(node)
                    -- A button's own text counts. A container only counts when it is a tiny wrapper
                    -- (<= 2 children) around one text widget; never a big container such as the chat
                    -- root, whose "first child text" depends on random table order.
                    local text
                    safe(function()
                        if node.GetText then text = node:GetText() end
                    end)
                    if text and tostring(text) ~= "" then return tostring(text) end
                    local cnt, first = 0, ""
                    if node.children then
                        for c in pairs(node.children) do
                            cnt = cnt + 1
                            local t2
                            safe(function()
                                if c.GetString then t2 = c:GetString() end
                                if not t2 and c.GetText then t2 = c:GetText() end
                            end)
                            if t2 and tostring(t2) ~= "" and first == "" then first = tostring(t2) end
                        end
                    end
                    if cnt <= 2 then return first end
                    return ""
                end

                local function walk(node, depth)
                    if not node or depth > 14 or seen[node] then return end
                    if isWidget(node) then
                        local text = widgetText(node)
                        if text == "Day" or text:match("^Day%s*$") then
                            PRETTY["Chat.Day"] = "Day / Season / Moon"
                            add("Chat.Day", node, true)
                        end
                        local tl = text:lower()
                        if tl == "close" or text == "Close" then
                            PRETTY["Chat.Close"] = "Chat Close"
                            add("Chat.Close", node, true)
                        end
                        local nm = tostring(node.name or "")
                        if nm == "MW_bb" then
                            PRETTY["Chat.Fig"] = "Fig Tree Toggle"
                            add("Chat.Fig", node, true)
                        end
                    end
                    if node.children then
                        for c in pairs(node.children) do
                            walk(c, depth + 1)
                        end
                    end
                    if type(node) == "table" then
                        for i = 1, 30 do
                            local c = node[i]
                            if c and c ~= node then walk(c, depth + 1) end
                        end
                    end
                end
                walk(s.root or s, 0)
                end
            end
        end
        table.sort(out, function(a, b) return a.label < b.label end)
        return out
    end

    ------------------------------------------------------------------ normal HUD mode (no chat widgets)
    if not P then return out end

    for key, value in pairs(P) do
        if type(key) == "string" and key:sub(1, 1) == "_" then
            add(key, value)
            if not isWidget(value) and type(value) == "table" then
                for i, child in pairs(value) do
                    add(key .. "[" .. tostring(i) .. "]", child)
                end
            end
        end
    end

    local C = P.HUD and P.HUD.controls
    if C then
        for key in pairs(ALLOW_C) do
            if key ~= "mm" then
                add("C." .. key, C[key])
            end
        end
        if C.mm and isWidget(C.mm) then
            add("C.mm", C.mm, true)
        end
        local rr = C.right_root
        if rr then
            add("C.right_root.tt", rr.tt)
        end
    end

    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

rawset(_G, "MW_ApplyPos", function(opts)
    local t = rawget(_G, "MW_BP_POS") or {}
    local n = 0
    for _, item in ipairs(collect(opts)) do
        local o = t[item.label]
        local hit = false
        if o and o.x and o.y then
            if pcall(function() item.widget:SetPosition(o.x, o.y) end) then hit = true end
        end
        if applyScaleTo(item.label, item.widget) then hit = true end
        if hit then n = n + 1 end
    end
    -- Also try direct known HUD paths (works even if collect filters change)
    local P = rawget(_G, "ThePlayer")
    if P then
        local function try(label, w)
            local o = t[label]
            local hit = false
            if o and w and w.SetPosition then
                if pcall(function() w:SetPosition(o.x, o.y) end) then hit = true end
            end
            if w and applyScaleTo(label, w) then hit = true end
            if hit then n = n + 1 end
        end
        for k, v in pairs(P) do
            if type(k) == "string" and k:sub(1, 1) == "_" then
                try(k, v)
                if type(v) == "table" and not (v.SetPosition) then
                    for i, c in pairs(v) do try(k .. "[" .. tostring(i) .. "]", c) end
                end
            end
        end
        local C = P.HUD and P.HUD.controls
        if C then
            for _, k in ipairs({ "MW_cb", "hpb", "ab", "ab1", "ab2", "bl", "bm", "mm" }) do
                try("C." .. k, C[k])
            end
            if C.mm then try("C.mm", C.mm) end
            if C.right_root then try("C.right_root.tt", C.right_root.tt) end
        end
    end
    return n
end)

loadPos()
loadScale()

---------------------------------------------------------------- UI helpers
local function mkText(parent, x, y, size, str, width, colour, font)
    local t = parent:AddChild(Text(font or CHATFONT, size, ""))
    t:SetPosition(x, y)
    if width then safe(function() t:SetRegionSize(width, size + 12) end) end
    if colour then safe(function() t:SetColour(colour[1], colour[2], colour[3], colour[4] or 1) end) end
    t:SetString(str or "")
    return t
end

local function mkBox(parent, x, y, w, h, alpha)
    local b = parent:AddChild(Image("images/global.xml", "square.tex"))
    b:SetPosition(x, y)
    b:ScaleToSize(w, h)
    b:SetTint(.055, .075, .095, alpha or .52)
    return b
end

-- Gold DST buttons when StandardButton exists; warm parchment fallback otherwise.
local function mkBtn(parent, x, y, w, h, label, fn, tint)
    if TEMPLATES and TEMPLATES.StandardButton then
        local b = parent:AddChild(TEMPLATES.StandardButton(fn, label, {w, h}))
        b:SetPosition(x, y)
        return b
    end
    local b = parent:AddChild(ImageButton("images/global.xml", "square.tex", "square.tex", "square.tex"))
    b:SetPosition(x, y)
    if b.image then
        b.image:ScaleToSize(w, h)
        local r, g, bl = .42, .32, .18
        if tint then r, g, bl = tint[1], tint[2], tint[3] end
        b.image:SetTint(r, g, bl, 1)
    end
    local t = b:AddChild(Text(CHATFONT, 22, ""))
    t:SetString(label)
    safe(function() t:SetColour(UICOLOURS.GOLD_SELECTED[1], UICOLOURS.GOLD_SELECTED[2], UICOLOURS.GOLD_SELECTED[3], 1) end)
    b:SetOnClick(fn)
    return b
end

-- Hold-to-repeat (first step immediately, then every `rate` seconds while held)
local function mkHoldBtn(parent, x, y, w, h, label, fn, tint, rate)
    rate = rate or 0.07
    local b
    if TEMPLATES and TEMPLATES.StandardButton then
        b = parent:AddChild(TEMPLATES.StandardButton(function() end, label, {w, h}))
        b:SetPosition(x, y)
    else
        b = parent:AddChild(ImageButton("images/global.xml", "square.tex", "square.tex", "square.tex"))
        b:SetPosition(x, y)
        if b.image then
            b.image:ScaleToSize(w, h)
            local r, g, bl = .42, .32, .18
            if tint then r, g, bl = tint[1], tint[2], tint[3] end
            b.image:SetTint(r, g, bl, 1)
        end
        local tx = b:AddChild(Text(CHATFONT, 22, ""))
        tx:SetString(label)
        safe(function() tx:SetColour(UICOLOURS.GOLD_SELECTED[1], UICOLOURS.GOLD_SELECTED[2], UICOLOURS.GOLD_SELECTED[3], 1) end)
    end
    local function stop()
        if b._holdTask then
            safe(function() b._holdTask:Cancel() end)
            b._holdTask = nil
        end
    end
    local function start()
        stop()
        safe(fn)
        if b.inst then
            b._holdTask = b.inst:DoPeriodicTask(rate, function()
                if not b.focus then stop() return end
                safe(fn)
            end)
        end
    end
    -- Prefer control events so mobile touch hold works
    local old = b.OnControl
    b.OnControl = function(s, control, down)
        if control == CONTROL_ACCEPT or control == CONTROL_PRIMARY then
            if down then start() else stop() end
            return true
        end
        if old then return old(s, control, down) end
    end
    -- Also stop if the widget loses focus mid-hold
    local og = b.OnLoseFocus
    b.OnLoseFocus = function(s, ...)
        stop()
        if og then return og(s, ...) end
    end
    -- Click still fires one step (StandardButton path)
    if b.SetOnClick then
        b:SetOnClick(function() safe(fn) end)
    end
    return b
end

local function localPos(w)
    return safe(function() return w:GetPosition() end)
end

local function screenOf(w)
    local p = localPos(w)
    if not p then return nil end
    local parent = w.parent
    local wp = safe(function() return parent:GetWorldPosition() end)
    local sc = safe(function() return parent:GetScale() end)
    local k = (sc and sc.x and math.abs(sc.x) > .0001) and sc.x or 1
    if not wp then
        local ww = safe(function() return w:GetWorldPosition() end)
        if ww then return ww.x, ww.y, p.x, p.y, k end
        return nil
    end
    return wp.x + p.x * k, wp.y + p.y * k, p.x, p.y, k
end

local function fracHints(sx, sy)
    local W, H = TheSim:GetScreenSize()
    if not H or H < 1 then return "?", "?" end
    local fromRight = (W - sx) / H
    local xExpr = sx > W * 0.55 and string.format("W-%.4f*H", fromRight) or string.format("%.4f*H", sx / H)
    return xExpr, string.format("%.4f*H", sy / H)
end

---------------------------------------------------------------- highlight
local function tintTargetOf(w)
    if w.image and w.image.SetTint then return w.image end
    if w.SetTint then return w end
    if w.bg and w.bg.SetTint then return w.bg end
    return nil
end

local function restoreInvis(label, w, h)
    if not w then return end
    if ALWAYS_INVIS[label] or (h and h.forceInvis) then
        -- One-tap console and similar: force near-invisible + can stay "shown" for hits
        local tt = tintTargetOf(w)
        if tt then safe(function() tt:SetTint(1, 1, 1, 0.02) end) end
        -- Keep widget in tree but invisible; original code uses very low alpha, not Hide
        return
    end
    if h and h.wasHidden then
        safe(function() w:Hide() end)
    end
end

local function clearHighlight(self)
    local h = self.hl
    if not h then return end
    if h.hLine then safe(function() h.hLine:Kill() end) end
    if h.vLine then safe(function() h.vLine:Kill() end) end
    local w, label = h.widget, h.label
    if w then
        if h.tintTarget and h.origTint and not (ALWAYS_INVIS[label] or h.forceInvis) then
            local ot = h.origTint
            safe(function() h.tintTarget:SetTint(ot[1], ot[2], ot[3], ot[4] or 1) end)
        end
        restoreInvis(label, w, h)
    end
    self.hl = nil
end

local function applyHighlight(self, item)
    clearHighlight(self)
    if not item or not item.widget then return end
    local w, label = item.widget, item.label
    if not isWidget(w) then return end

    local h = { widget = w, label = label, wasHidden = false, forceInvis = ALWAYS_INVIS[label] == true }

    local wasShown = true
    safe(function()
        if w.shown == false then wasShown = false end
    end)
    if not wasShown then
        h.wasHidden = true
        safe(function() w:Show() end)
    end
    safe(function() if w.MoveToFront then w:MoveToFront() end end)

    local tt = tintTargetOf(w)
    if tt then
        h.tintTarget = tt
        -- Remember prior tint roughly
        if ALWAYS_INVIS[label] then
            h.origTint = { 1, 1, 1, 0.02 }
        else
            h.origTint = { 1, 1, 1, 0.5 }
        end
        safe(function() tt:SetTint(ORANGE[1], ORANGE[2], ORANGE[3], 1) end)
    end

    -- Crosshair in the button's parent (same local space → stays centered while nudging)
    local parent = w.parent
    local p = localPos(w)
    if parent and p then
        local W, H = TheSim:GetScreenSize()
        local sc = safe(function() return parent:GetScale() end)
        local k = (sc and sc.x and math.abs(sc.x) > .0001) and math.abs(sc.x) or 1
        local long = math.max(W or 1280, H or 720) / k * 1.2
        local thick = 4 / k

        local hLine = parent:AddChild(Image("images/global.xml", "square.tex"))
        hLine:SetTint(ORANGE[1], ORANGE[2], ORANGE[3], 0.9)
        hLine:ScaleToSize(long, thick)
        hLine:SetPosition(p.x, p.y)
        hLine:SetClickable(false)
        safe(function() if hLine.MoveToFront then hLine:MoveToFront() end end)

        local vLine = parent:AddChild(Image("images/global.xml", "square.tex"))
        vLine:SetTint(ORANGE[1], ORANGE[2], ORANGE[3], 0.9)
        vLine:ScaleToSize(thick, long)
        vLine:SetPosition(p.x, p.y)
        vLine:SetClickable(false)
        safe(function() if vLine.MoveToFront then vLine:MoveToFront() end end)

        safe(function() if w.MoveToFront then w:MoveToFront() end end)
        h.hLine, h.vLine = hLine, vLine
    end

    self.hl = h
end

local function updateTracers(self)
    local h = self.hl
    if not h or not h.widget then return end
    local p = localPos(h.widget)
    if not p then return end
    if h.hLine then safe(function() h.hLine:SetPosition(p.x, p.y) end) end
    if h.vLine then safe(function() h.vLine:SetPosition(p.x, p.y) end) end
end

---------------------------------------------------------------- mw_macro inject
-- The coordinates live ONLY in mw_bp_pos. mw_macro gets exactly one single-line apply snippet that
-- reads that file at run time. This function never adds a second copy: it recognises the existing
-- one, replaces it in place if it is an older version, and sweeps up broken leftovers.
local function isApplyLine(line)
    if line:sub(1, #APPLY_OLD_HEAD) == APPLY_OLD_HEAD then return true end
    for _, m in ipairs(APPLY_OLD) do
        if line:find(m, 1, true) then return true end
    end
    return false
end

local function ensureApplyInMacro(cb)
    if type(APPLY_SNIPPET) ~= "string" or #APPLY_SNIPPET < 20 then
        if cb then cb("error", "snippet empty") end
        return
    end
    if APPLY_SNIPPET:find(NL, 1, true) or APPLY_SNIPPET:find(string.char(13), 1, true) then
        -- a line break inside the snippet would split it into broken macro lines
        if cb then cb("error", "snippet contains a line break") end
        return
    end
    TheSim:GetPersistentString("mw_macro", function(ok, s)
        s = (ok and s) or ""
        local lines, found, pos = {}, {}, nil
        for line in s:gmatch("[^" .. NL .. "\r]+") do
            if isApplyLine(line) then
                found[#found + 1] = line
                pos = pos or (#lines + 1) -- first copy marks where it lives
            else
                lines[#lines + 1] = line
            end
        end
        if #found == 1 and found[1] == APPLY_SNIPPET then
            if cb then cb("present", "already in mw_macro") end
            return
        end
        table.insert(lines, pos or (#lines + 1), APPLY_SNIPPET)
        if s ~= "" then TheSim:SetPersistentString("mw_macro_sv", s, false) end -- backup before touching it
        TheSim:SetPersistentString("mw_macro", table.concat(lines, NL), false)
        if cb then
            cb(#found == 0 and "added" or "updated", (#found == 0 and "added once") or ("replaced " .. #found .. " old line(s) with 1"))
        end
    end)
end

---------------------------------------------------------------- screen
local BP = Class(Screen, function(self)
    Screen._ctor(self, "MWButtonPlacer")
    rawset(_G, "MW_BP_SCREEN", self)
    self.chatOn = false
    self.chatScreen = nil
    self.targets = collect({ includeChat = false })
    self.index = 1
    self.stepIndex = 4
    self.root = self:AddChild(Widget("root"))
    self.root:SetVAnchor(ANCHOR_MIDDLE)
    self.root:SetHAnchor(ANCHOR_MIDDLE)
    self.root:SetScaleMode(SCALEMODE_PROPORTIONAL)
    local sw, sh = TheSim:GetScreenSize()
    local fit = math.min(1, (sh or 720) / 720, (sw or 1280) / 1280)
    fit = math.max(.62, fit * .94)
    self.root:SetScale(fit)
    self.uiFit, self.sw, self.sh = fit, sw, sh

    mkBox(self.root, 0, -40, 590, 600, .48)
    mkBox(self.root, 0, 210, 574, 58, .62)
    self.title = mkText(self.root, 0, 210, 26, "BUTTON PLACER  ·  DRAG HERE", 520, UICOLOURS.GOLD_SELECTED, HEADERFONT)

    mkBtn(self.root, -155, 150, 52, 44, "<", function() self:Select(-1) end)
    self.name = mkText(self.root, 0, 150, 18, "Scanning...", 240, { .94, .96, 1, 1 })
    mkBtn(self.root, 155, 150, 52, 44, ">", function() self:Select(1) end)

    mkBtn(self.root, -135, 85, 64, 44, "-", function() self:ChangeStep(-1) end)
    self.stepText = mkText(self.root, 0, 85, 22, "Step: 25 px", 190, { 1, .88, .55, 1 })
    mkBtn(self.root, 135, 85, 64, 44, "+", function() self:ChangeStep(1) end)

    mkHoldBtn(self.root, 0, 20, 64, 54, "▲", function() self:Nudge(0, 1) end, { .22, .34, .42, 1 }, 0.07)
    mkHoldBtn(self.root, -72, -45, 64, 54, "◀", function() self:Nudge(-1, 0) end, { .22, .34, .42, 1 }, 0.07)
    mkHoldBtn(self.root, 72, -45, 64, 54, "▶", function() self:Nudge(1, 0) end, { .22, .34, .42, 1 }, 0.07)
    mkHoldBtn(self.root, 0, -110, 64, 54, "▼", function() self:Nudge(0, -1) end, { .22, .34, .42, 1 }, 0.07)

    self.posText = mkText(self.root, 0, -175, 17, "", 560, { .82, .88, .94, 1 })
    self.hintText = mkText(self.root, 0, -205, 15, "", 560, { .7, .78, .88, 1 })

    -- Refresh = reset CURRENT widget to last saved position (keeps tracers)
    mkBtn(self.root, -195, -250, 110, 42, "Reset", function() self:ResetCurrent() end, { .18, .34, .28, 1 })
    mkBtn(self.root, 0, -250, 110, 42, "Save", function() self:SavePos() end, { .28, .42, .28, 1 })
    mkBtn(self.root, 195, -250, 110, 42, "Close", function() self:DismissChat() TheFrontEnd:PopScreen() end, { .42, .2, .2, 1 })

    self.chatOn = false
    self.chatScreen = nil  -- instance we pushed, if any
    self.chatBtn = mkBtn(self.root, -100, -300, 140, 36, "Chat: off", function() self:ToggleChat() end, { .30, .28, .38, 1 })
    mkBtn(self.root, 100, -300, 140, 36, "Rescan", function() self:Rescan() end, { .22, .30, .40, 1 })
    mkBtn(self.root, 0, -345, 160, 36, "Apply all", function()
        local n = MW_ApplyPos()
        self.posText:SetString("Applied " .. tostring(n) .. " saved position(s).")
        updateTracers(self)
        self:Update()
    end, { .22, .30, .40, 1 })

    -- Size slider (right side, vertical). Sizes are saved like positions (mw_bp_scale) and re-applied at startup.
    self.sl = { x = 258, y = -10, h = 220 }
    self.slTrack = mkBox(self.root, self.sl.x, self.sl.y, 10, self.sl.h, .85)
    local mid = mkBox(self.root, self.sl.x, self.sl.y, 28, 2, .95)
    safe(function() mid:SetTint(UICOLOURS.GOLD[1], UICOLOURS.GOLD[2], UICOLOURS.GOLD[3], .9) end)
    self.slHandle = self.root:AddChild(Image("images/global.xml", "square.tex"))
    self.slHandle:ScaleToSize(22, 12)
    -- solid gold/yellow so it reads clearly on the dark track
    self.slHandle:SetTint(1, .82, .18, 1)
    for i, ch in ipairs({ "S", "I", "Z", "E" }) do
        mkText(self.root, 222, self.sl.y + 39 - (i - 1) * 26, 20, ch, 30, UICOLOURS.GOLD_SELECTED, HEADERFONT)
    end
    self.slVal = mkText(self.root, self.sl.x, self.sl.y + self.sl.h / 2 + 12, 17, "x1.00", 90, { 1, .88, .55, 1 })
    self.slOne = mkBtn(self.root, self.sl.x, self.sl.y - self.sl.h / 2 - 30, 70, 34, "1x", function() self:SetSizeMult(1) end, { .22, .30, .40, 1 })

    self.dragState = {}
    -- Touch coords: pixels, origin bottom-left (finger up = larger y) — same model as the working list scroller.
    -- Map design space → screen with min(W/1280, H/720) * fit (no GetWorldPosition; that coord space broke hits).
    local function clamp01(v)
        if v < 0 then return 0 end
        if v > 1 then return 1 end
        return v
    end
    -- Pixels per panel unit. Measured from the live widgets (works whatever scale rule the screen uses:
    -- phone, iPad, rotated); only if the measurement looks wrong does it fall back to the screen height rule.
    local function wpos(w) return safe(function() return w:GetWorldPosition() end) end
    local function uiScale()
        local W, H = TheSim:GetScreenSize()
        W, H = W or self.sw or 1280, H or self.sh or 720
        self.sw, self.sh = W, H
        local fit = self.uiFit or 1
        local cand = (H / 720) * fit
        local lo = math.min(cand, math.min(W / 1280, H / 720) * fit)
        local hi = math.max(cand, math.min(W / 1280, H / 720) * fit)
        local a, b = self.slTrack and wpos(self.slTrack), self.slOne and wpos(self.slOne)
        if a and b and a.y and b.y then
            local kk = math.abs(a.y - b.y) / (self.sl.h / 2 + 30)
            if kk >= lo * .6 and kk <= hi * 1.4 then return kk, W, H, a end
        end
        return cand, W, H, nil
    end
    -- Where the panel point (lx, ly) is on screen, in touch pixels (origin bottom-left)
    local function toScreen(lx, ly)
        local k, W, H, a = uiScale()
        local rp = self.root:GetPosition()
        local rx, ry = rp and rp.x or 0, rp and rp.y or 0
        local ex, ey = W / 2 + (rx + lx) * k, H / 2 + (ry + ly) * k
        if a then
            -- trust the live world position if it matches the formula's centre (same pixel space)
            local ax, ay = a.x + (lx - self.sl.x) * k, a.y + (ly - self.sl.y) * k
            if math.abs(ax - ex) < H * .08 and math.abs(ay - ey) < H * .08 then return ax, ay, k, H end
        end
        return ex, ey, k, H
    end
    local function trackScreen()
        local sx, yTop, k, H = toScreen(self.sl.x, self.sl.y + self.sl.h / 2)
        local _, yBot = toScreen(self.sl.x, self.sl.y - self.sl.h / 2)
        return sx, yTop, yBot, k, H
    end
    local function projectTitle()
        local tx, ty, k = toScreen(0, 210)
        return tx, ty, k
    end
    local function inTitle(x, y)
        local tx, ty, k = projectTitle()
        local halfW, halfH = 290 * k, 36 * k
        return math.abs(x - tx) <= halfW and math.abs(y - ty) <= halfH
    end
    local function inSlider(x, y)
        local sx, yTop, yBot, k, H = trackScreen()
        -- finger-sized: at least ~3.5% of the screen height each side, so it grabs on any screen
        local padX, padY = math.max(26 * k, H * .035), math.max(16 * k, H * .025)
        local lo, hi = math.min(yBot, yTop), math.max(yBot, yTop)
        return math.abs(x - sx) <= padX and y >= lo - padY and y <= hi + padY
    end
    self.dragSlider = function(x, y)
        local _, yTop, yBot = trackScreen()
        local span = yTop - yBot
        if math.abs(span) < 1 then return end
        -- finger at top of track (larger y) → t=1 (biggest); bottom → t=0
        local t = clamp01((y - yBot) / span)
        self:SetSizeT(t)
    end
    self.clearDrag = function()
        for k in pairs(self.dragState) do self.dragState[k] = nil end
    end
    self.touchHandlers = {
        TheInput:AddTouchStartHandler(function(i, x, y)
            -- drop any stale drag for this finger (missed touch-end can brick the slider)
            self.dragState[i] = nil
            if inTitle(x, y) then
                local rp = self.root:GetPosition()
                local k = uiScale()
                self.dragState[i] = { x = x, y = y, rx = rp.x, ry = rp.y, k = k }
                return
            end
            if inSlider(x, y) and self:Current() then
                self.dragState[i] = { slider = true }
                self.dragSlider(x, y)
            end
        end),
        TheInput:AddTouchMoveHandler(function(i, x, y)
            local d = self.dragState[i]
            if not d then return end
            if d.slider then
                if not self:Current() then self.dragState[i] = nil return end
                self.dragSlider(x, y)
                return
            end
            local k = d.k or uiScale()
            local dx, dy = x - d.x, y - d.y
            self.root:SetPosition(d.rx + dx / math.max(.01, k), d.ry + dy / math.max(.01, k))
        end),
        TheInput:AddTouchEndHandler(function(i) self.dragState[i] = nil end),
    }

    loadPos(function()
        safe(function() MW_ApplyPos() end)
        if self.inst then
            self.inst:DoTaskInTime(0.3, function()
                if self.inst and self.inst:IsValid() then safe(function() MW_ApplyPos() end) self:Update() end
            end)
        end
        if self.Update then self:Update() end
    end)
    self:Update()
end)

function BP:Current()
    return self.targets[self.index]
end

-- Reset current button to its saved position; keep highlight + tracers
function BP:ResetCurrent()
    local item = self:Current()
    if not item then
        self.posText:SetString("Nothing selected.")
        return
    end
    local t = rawget(_G, "MW_BP_POS") or {}
    local o = t[item.label]
    -- size goes back to the saved size (or the button's own size if none is saved)
    local st = rawget(_G, "MW_BP_SCALE") or {}
    local mult = st[item.label] or 1
    item.widget.MW_mult = mult
    pcall(function() setScaleOn(item.widget, baseOf(item.label, item.widget) * mult) end)
    if not o then
        updateTracers(self)
        self:Update()
        self.posText:SetString("No saved position for " .. item.label .. " (size reset).")
        return
    end
    local ok = pcall(function() item.widget:SetPosition(o.x, o.y) end)
    if not ok then
        self.posText:SetString("Could not reset this widget.")
        return
    end
    updateTracers(self)
    self:Update()
    self.posText:SetString(string.format("Reset %s → %.1f, %.1f", item.label, o.x, o.y))
end

-- Full rescan of widget list (does not move anything)
function BP:Rescan()
    local oldLabel = self:Current() and self:Current().label
    local keep = self:Current() and self:Current().widget
    self.targets = collect({ includeChat = self.chatOn })
    self.index = 1
    if oldLabel then
        for i, v in ipairs(self.targets) do
            if v.label == oldLabel or v.widget == keep then self.index = i break end
        end
    end
    if #self.targets == 0 and self.inst then
        self.inst:DoTaskInTime(0.15, function()
            if not self.inst or not self.inst:IsValid() then return end
            self.targets = collect({ includeChat = self.chatOn })
            self.index = 1
            self:Update()
            self.posText:SetString("Rescan: " .. tostring(#self.targets) .. " button(s).")
        end)
    end
    self:Update()
    self.posText:SetString("Rescan: " .. tostring(#self.targets) .. " button(s)" .. (self.chatOn and " +chat" or "") .. ".")
end

function BP:SetChatBtnLabel(on)
    local label = on and "Chat: ON" or "Chat: off"
    safe(function()
        for c in pairs(self.chatBtn.children or {}) do
            if c.SetString then c:SetString(label) end
        end
    end)
end

-- Insert a screen into the stack UNDER the placer so we stay active and draw on top.
function BP:InsertChatUnderSelf(screen)
    local fe = TheFrontEnd
    local stack = fe and fe.screenstack
    if type(stack) ~= "table" then
        safe(function() fe:PushScreen(screen) end)
        return
    end
    local idx
    for i, s in ipairs(stack) do
        if s == self then idx = i break end
    end
    if not idx then
        safe(function() fe:PushScreen(screen) end)
        return
    end
    -- Properly open the screen without making it active
    safe(function()
        if screen.OnBecomeActive then
            -- skip OnBecomeActive so it does not steal focus
        end
        screen:Show()
    end)
    table.insert(stack, idx, screen)
    self.chatScreen = screen
    self.chatInserted = true
end

function BP:DismissChat()
    if not self.chatScreen and not self.chatOn then return end
    local fe = TheFrontEnd
    local stack = fe and fe.screenstack
    local chat = self.chatScreen
    self.chatOn = false
    self.chatScreen = nil
    self:SetChatBtnLabel(false)

    if not chat then return end

    -- Remove from stack without relying on it being active
    if type(stack) == "table" then
        for i = #stack, 1, -1 do
            if stack[i] == chat then
                table.remove(stack, i)
                break
            end
        end
    end
    -- If it somehow became active, pop it
    safe(function()
        if fe:GetActiveScreen() == chat then
            fe:PopScreen()
        end
    end)
    safe(function() chat:StopUpdating() end)
    safe(function()
        if chat.OnDestroy then chat:OnDestroy() end
    end)
    safe(function() chat:Kill() end)
    self.chatInserted = false
end

function BP:ToggleChat()
    if self.chatOn then
        self:DismissChat()
        self:Rescan()
        self.posText:SetString("Chat closed — back to HUD buttons.")
        return
    end

    self.chatOn = true
    self:SetChatBtnLabel(true)

    -- Already have a chat screen on the stack?
    local existing = nil
    local fe = TheFrontEnd
    if fe and fe.screenstack then
        for i = 1, #fe.screenstack do
            local s = fe.screenstack[i]
            local n = tostring(s and s.name or ""):lower()
            if s and s ~= self and n:find("chat", 1, true) then
                existing = s
                break
            end
        end
    end

    if existing then
        self.chatScreen = existing
        self.chatInserted = false
        safe(function() existing:Show() end)
        -- Ensure we (placer) remain the active / top screen
        if fe:GetActiveScreen() ~= self then
            -- move self to top if possible
            local stack = fe.screenstack
            for i = #stack, 1, -1 do
                if stack[i] == self then
                    table.remove(stack, i)
                    break
                end
            end
            stack[#stack + 1] = self
        end
        self:Rescan()
        safe(function()
            local tpos = rawget(_G, "MW_BP_POS") or {}
            for _, item in ipairs(self.targets) do
                local o = tpos[item.label]
                if o then pcall(function() item.widget:SetPosition(o.x, o.y) end) end
            end
        end)
        self.posText:SetString("Chat shown under placer. Only chat buttons listed.")
        return
    end

    local ok, CS = pcall(function() return require "screens/chatinputscreen" end)
    if not ok or not CS then
        self.chatOn = false
        self:SetChatBtnLabel(false)
        self.posText:SetString("Could not load chatinputscreen.")
        return
    end

    local screen
    local ok2, err = pcall(function() screen = CS() end)
    if not ok2 or not screen then
        self.chatOn = false
        self:SetChatBtnLabel(false)
        self.posText:SetString("Chat screen create failed: " .. tostring(err))
        return
    end

    -- ChatInputScreen:DoInit() calls SetAutopaused(true) and EnableDebugToggle(false); only its own
    -- Close() undoes that, and we never call Close() (we pull it off the stack by hand). Remember to undo it.
    self.chatMade = (self.chatMade or 0) + 1
    self:InsertChatUnderSelf(screen)

    -- Let _ctor hooks finish (Day / Fig buttons)
    if self.inst then
        self.inst:DoTaskInTime(0.1, function()
            if not self.inst or not self.inst:IsValid() then return end
            self:Rescan()
            -- Re-apply any saved Chat.* positions now that widgets exist
            safe(function()
                local tpos = rawget(_G, "MW_BP_POS") or {}
                for _, item in ipairs(self.targets) do
                    local o = tpos[item.label]
                    if o then pcall(function() item.widget:SetPosition(o.x, o.y) end) end
                end
            end)
            local n = #self.targets
            self.posText:SetString("Chat under placer — " .. n .. " chat button(s).")
        end)
    else
        self:Rescan()
    end
end

function BP:Select(delta)
    -- drop any in-progress slider/panel drag so size does not jump on the newly selected button
    if self.clearDrag then self.clearDrag() end
    local n = #self.targets
    if n > 0 then self.index = ((self.index - 1 + delta) % n) + 1 end
    self:Update()
end

function BP:ChangeStep(delta)
    self.stepIndex = math.max(1, math.min(#STEPS, self.stepIndex + delta))
    self:Update()
end

local SIZE_MIN, SIZE_MAX = .4, 2.5

-- current size as a multiple of the button's own scale (1 = untouched)
function BP:SizeMult()
    local item = self:Current()
    if not item then return nil end
    if item.widget.MW_mult then return item.widget.MW_mult end
    local base = baseOf(item.label, item.widget)
    local cur = scaleOf(item.widget)
    if not cur or not base or base <= 0 then return nil end
    return cur / base
end

function BP:SetSizeMult(m)
    local item = self:Current()
    if not item then return end
    m = math.max(SIZE_MIN, math.min(SIZE_MAX, m))
    local base = baseOf(item.label, item.widget)
    local ok = pcall(function()
        setScaleOn(item.widget, base * m)
        item.widget.MW_mult = m
    end)
    if not ok then
        self.posText:SetString("Could not resize this widget.")
        return
    end
    updateTracers(self)
    self:UpdateSlider()
end

function BP:SetSizeT(t)
    t = math.max(0, math.min(1, t))
    self:SetSizeMult(SIZE_MIN * (SIZE_MAX / SIZE_MIN) ^ t)
end

function BP:UpdateSlider()
    if not self.slHandle then return end
    local m = self:SizeMult()
    if not m then
        self.slHandle:Hide()
        self.slVal:SetString("")
        return
    end
    local t = math.log(math.max(SIZE_MIN, math.min(SIZE_MAX, m)) / SIZE_MIN) / math.log(SIZE_MAX / SIZE_MIN)
    self.slHandle:Show()
    self.slHandle:SetPosition(self.sl.x, self.sl.y - self.sl.h / 2 + t * self.sl.h)
    self.slVal:SetString(string.format("x%.2f", m))
end

function BP:Nudge(dx, dy)
    local item = self:Current()
    if not item then self:Update(); return end
    local w = item.widget
    local p = localPos(w)
    if not p then
        self.posText:SetString("Widget gone — tap Rescan.")
        return
    end
    local scale = 1
    safe(function()
        local s = w.parent:GetScale()
        if s and s.x and math.abs(s.x) > .0001 then scale = s.x end
    end)
    local step = STEPS[self.stepIndex]
    local ok = pcall(function() w:SetPosition(p.x + dx * step / scale, p.y + dy * step / scale) end)
    if not ok then
        self.posText:SetString("Could not move this widget.")
        return
    end
    self:Update()
end

function BP:SavePos()
    self.posText:SetString("Saving positions + apply snippet...")
    -- Merge with whatever is already on disk so chat/HUD saves do not wipe each other
    TheSim:GetPersistentString(POS_KEY, function(ok, s)
        local t = (ok and s and s ~= "") and parsePos(s) or (rawget(_G, "MW_BP_POS") or {})
        local n = 0
        for _, item in ipairs(self.targets) do
            local p = localPos(item.widget)
            if p then
                t[item.label] = { x = p.x, y = p.y }
                n = n + 1
            end
        end
        savePos(t)
        TheSim:GetPersistentString(SCALE_KEY, function(oks, ss)
            local st = (oks and ss and ss ~= "") and parseScale(ss) or (rawget(_G, "MW_BP_SCALE") or {})
            for _, item in ipairs(self.targets) do
                local m = item.widget.MW_mult
                if m then
                    if math.abs(m - 1) > .01 then st[item.label] = m else st[item.label] = nil end
                end
            end
            saveScale(st)
        end)
        ensureApplyInMacro(function(state, why)
            local extra = self.chatOn and " (incl. chat)" or ""
            -- verify: exactly one apply line, no broken pieces
            TheSim:GetPersistentString("mw_macro", function(ok2, mac)
                local c = 0
                if ok2 and mac then
                    for line in mac:gmatch("[^" .. NL .. "\r]+") do
                        if isApplyLine(line) then c = c + 1 end
                    end
                end
                local msg
                if state == "error" then
                    msg = "Saved " .. n .. " pos" .. extra .. " but apply line NOT written: " .. tostring(why)
                elseif c == 1 then
                    msg = "Saved " .. n .. " pos" .. extra .. " to mw_bp_pos. Apply line: " .. tostring(why) .. "."
                else
                    msg = "Saved " .. n .. " pos" .. extra .. " but mw_macro has " .. c .. " apply lines. Tap Save again."
                end
                self.posText:SetString(msg)
                self.hintText:SetString((c == 1 and state ~= "error") and "Positions apply on the next macro run (8.2) or restart." or "Tap Save again; check mw_macro write perms.")
                local P = rawget(_G, "MW_P")
                if type(P) == "function" then
                    P(msg, false)
                else
                    pcall(function() Networking_SystemMessage(msg) end)
                end
            end)
        end)
    end)
end

function BP:Update()
    local item = self:Current()
    self.stepText:SetString("Step: " .. tostring(STEPS[self.stepIndex]) .. " px")

    if not item then
        safe(function() self:UpdateSlider() end)
        clearHighlight(self)
        self.name:SetString("No HUD buttons found")
        self.posText:SetString("Run button commands first, then Rescan.")
        self.hintText:SetString("")
        return
    end

    if not self.hl or self.hl.widget ~= item.widget then
        applyHighlight(self, item)
    else
        updateTracers(self)
    end

    safe(function() self:UpdateSlider() end)
    local n = #self.targets
    self.name:SetString(string.format("%s  (%d/%d)", prettyName(item.label), self.index, n))

    local sx, sy, lx, ly = screenOf(item.widget)
    if lx then
        local saved = (rawget(_G, "MW_BP_POS") or {})[item.label]
        self.posText:SetString(string.format("Local: %.1f, %.1f%s", lx, ly, saved and "  [saved]" or ""))
        if sx then
            local xExpr, yExpr = fracHints(sx, sy)
            self.hintText:SetString(string.format("Screen ≈ %s , %s", xExpr, yExpr))
        else
            self.hintText:SetString("")
        end
    else
        self.posText:SetString("Widget is no longer available. Tap Rescan.")
        self.hintText:SetString("")
    end
end

function BP:OnControl(control, down)
    if BP._base.OnControl(self, control, down) then return true end
    if not down and control == CONTROL_CANCEL then
        self:DismissChat()
        TheFrontEnd:PopScreen()
        return true
    end
end

function BP:OnDestroy()
    clearHighlight(self)
    -- Must remove chat from the stack first so command screen becomes active and tappable
    self:DismissChat()
    -- Undo what ChatInputScreen:Close() would have undone (once per chat screen we built).
    local made = self.chatMade or 0
    self.chatMade = 0
    if made > 0 then
        safe(function()
            local sap = rawget(_G, "SetAutopaused")
            if sap then
                for _ = 1, made do sap(false) end
            end
            if TheInput and TheInput.EnableDebugToggle then TheInput:EnableDebugToggle(true) end
        end)
    end
    for _, h in ipairs(self.touchHandlers or {}) do safe(function() h:Remove() end) end
    if rawget(_G, "MW_BP_SCREEN") == self then rawset(_G, "MW_BP_SCREEN", nil) end
    local hidden = rawget(_G, "MW_BP_HIDDEN_SCREENS")
    rawset(_G, "MW_BP_HIDDEN_SCREENS", nil)
    if hidden then
        for _, s in ipairs(hidden) do safe(function() s:Show() end) end
    end
    local back = rawget(_G, "MW_BP_RETURN_SCREEN")
    rawset(_G, "MW_BP_RETURN_SCREEN", nil)
    if back then safe(function() back:Show() end) end
    if BP._base.OnDestroy then BP._base.OnDestroy(self) end
end

TheFrontEnd:PushScreen(BP())
