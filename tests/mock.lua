-- Simule l'API de WoW Forever pour NanShield Forever, valeurs secrètes comprises.
-- usage : lua5.1 tests/mock.lua settings|nosettings Locales.lua NanShieldForever.lua Options.lua
local mode = arg[1]
local files = { arg[2], arg[3], arg[4] }
local failures = 0
local realPrint = print
local function check(cond, msg)
    if not cond then failures = failures + 1; realPrint("ECHEC : " .. msg) end
end

-- Valeur secrète : toute comparaison, tout calcul ou concaténation lève une erreur.
local SECRET = {}
local function forbid() error("operation sur une valeur secrete", 2) end
local secretMT = { __lt = forbid, __le = forbid, __eq = forbid, __add = forbid, __sub = forbid,
    __mul = forbid, __div = forbid, __unm = forbid, __concat = forbid, __tostring = forbid }
local function secret(v) return setmetatable({ [SECRET] = v }, secretMT) end
local function reveal(v) if type(v) == "table" and rawget(v, SECRET) then return rawget(v, SECRET) end return v end
issecretvalue = function(v) return type(v) == "table" and rawget(v, SECRET) ~= nil end

local now, absorb, inCombat = 100, 0, false
GetTime = function() return now end
GetLocale = function() return "frFR" end
UnitGetTotalAbsorbs = function(unit)
    assert(unit == "player")
    if inCombat then return secret(absorb) end
    return absorb
end
C_Timer = { After = function() end }
SlashCmdList = {}
local printed = {}
print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end

local function region(kind)
    local o = { kind = kind, points = {} }
    function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function o:ClearAllPoints() self.points = {} end
    function o:GetPoint() return "CENTER", nil, "CENTER", 100, 30 end
    function o:SetAllPoints(t) self.all = t end
    function o:SetTexture(path, h, v) self.path, self.wrapH, self.wrapV = path, h, v end
    function o:SetTexCoord(...) self.coords = { ... } end
    function o:SetBlendMode(m) self.blend = m end
    function o:SetVertexColor(r, g, b) self.color = { r, g, b } end
    function o:SetTextColor(r, g, b) self.color = { r, g, b } end
    function o:Show() self.hidden = false end
    function o:Hide() self.hidden = true end
    function o:SetShown(on) self.hidden = not on end
    function o:IsShown() return not self.hidden end
    function o:SetScale(v) self.scale = v end
    function o:GetScale() return self.scale or 1 end
    function o:SetAlpha(v) self.alpha = v end
    function o:SetFrameStrata(v) self.strata = v end
    function o:SetSize(w, h) self.w, self.h = w, h end
    function o:GetCenter() return 500, 400 end
    function o:SetFont(path, size, flags) self.font = path; self.size = size; self.flags = flags; return true end
    function o:SetFormattedText(fmt, v)
        assert(type(fmt) == "string")
        self.text = string.format(fmt, reveal(v))
    end
    return setmetatable(o, { __index = function(_, k) if type(k) == "string" and k:match("^%u") then return function() end end end })
end

local frames, textures, fonts = {}, {}, {}
local function frame(kind, name, parent)
    local f = region(kind)
    f.parent, f.scripts, f.events = parent, {}, {}
    -- Comme dans WoW : un script de souris ou RegisterForDrag active la souris.
    function f:SetScript(ev, fn)
        self.scripts[ev] = fn
        if fn and (ev:match("^OnMouse") or ev:match("^OnDrag") or ev == "OnEnter" or ev == "OnLeave" or ev == "OnClick") then
            self.mouse = true
        end
    end
    function f:RegisterForDrag(...) if ... then self.mouse = true end end
    function f:EnableMouse(on) self.mouse = on and true or false end
    function f:IsMouseEnabled() return self.mouse == true end
    function f:RegisterEvent(ev) self.events[ev] = true end
    function f:UnregisterEvent(ev) self.events[ev] = nil end
    function f:RegisterUnitEvent(ev, unit) assert(unit == "player"); self.events[ev] = true end
    function f:CreateTexture() local t = region("Texture"); textures[#textures + 1] = t; return t end
    function f:CreateFontString() local t = region("FontString"); fonts[#fonts + 1] = t; return t end
    function f:SetClipsChildren(on) self.clips = on end
    if kind == "StatusBar" then
        f.min, f.max, f.value = 0, 1, 0
        f.fill = region("Texture")
        function f:GetStatusBarTexture() return self.fill end
        function f:SetMinMaxValues(lo, hi)
            assert(not issecretvalue(lo) and not issecretvalue(hi))
            self.min, self.max = lo, hi
        end
        function f:SetValue(v) self.value = v end   -- accepte une valeur secrète
        function f:Fill()
            local v = reveal(self.value)
            if v <= self.min then return 0 end
            if v >= self.max then return 1 end
            return (v - self.min) / (self.max - self.min)
        end
    end
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
CreateFrame = frame
UIParent = frame("Frame")
function UIParent:GetCenter() return 400, 300 end
geterrorhandler = function() return function(e) check(false, "erreur : " .. tostring(e)) end end

-- API Settings de Blizzard, réduite à ce que la page utilise.
local registered, callbacks, buttons, widgets, evcb, opened, category = {}, {}, {}, {}, {}, nil, nil
if mode == "settings" then
    Settings = {
        VarType = { Number = "number", Boolean = "boolean" },
        RegisterVerticalLayoutCategory = function(name)
            category = { name = name, GetID = function() return 42 end }
            local layout = { AddInitializer = function(_, i) assert(i) end }
            return category, layout
        end,
        RegisterAddOnSetting = function(cat, var, key, tbl, varType, name, default)
            assert(cat == category and type(tbl) == "table" and type(name) == "string")
            assert(type(default) == varType, var .. " : type du defaut")
            if tbl[key] == nil then tbl[key] = default end
            local st = { var = var, default = default }
            function st:SetValue(v)
                tbl[key] = v
                for _, cb in ipairs(callbacks[var] or {}) do cb(nil, self, v) end
            end
            function st:GetValue() return tbl[key] end
            registered[key] = st
            return st
        end,
        SetOnValueChangedCallback = function(var, fn)
            callbacks[var] = callbacks[var] or {}
            table.insert(callbacks[var], fn)
        end,
        CreateSliderOptions = function(lo, hi, step)
            return { lo = lo, hi = hi, SetLabelFormatter = function(self, _, f) self.fmt = f end }
        end,
        CreateSlider = function(_, st, o) assert(o.fmt(5)); widgets[#widgets + 1] = st.var end,
        CreateCheckbox = function(_, st) widgets[#widgets + 1] = st.var end,
        CreateDropdown = function(_, st, getter)
            assert(#getter() == 2); widgets[#widgets + 1] = st.var
        end,
        CreateControlTextContainer = function()
            local c = { d = {} }
            function c:Add(v, t) table.insert(self.d, { value = v, text = t }) end
            function c:GetData() return self.d end
            return c
        end,
        RegisterAddOnCategory = function(c) assert(c == category) end,
        OpenToCategory = function(id) opened = id end,
    }
    MinimalSliderWithSteppersMixin = { Label = { Right = 1 } }
    CreateSettingsListSectionHeaderInitializer = function(t) return { header = t } end
    CreateSettingsButtonInitializer = function(name, text, click, tip, tags)
        assert(type(click) == "function" and tags == false); buttons[name] = click; return { button = name }
    end
    SettingsPanel = { shown = true, IsShown = function(self) return self.shown end }
    HideUIPanel = function(f) f.shown = false end
    EventRegistry = { RegisterCallback = function(_, ev, fn) evcb[ev] = fn end }
    ColorPickerFrame = {
        SetupColorPickerAndShow = function(self, info) self.info = info end,
        GetColorRGB = function() return 1, 0, 0 end,
    }
end

local ns = {}
for _, f in ipairs(files) do assert(loadfile(f))("NanShieldForever", ns) end
local holder = NanShieldForeverFrame
check(holder ~= nil, "cadre NanShieldForeverFrame cree")
local L = ns.L

local function fire(ev, ...) holder.scripts.OnEvent(holder, ev, ...) end
fire("ADDON_LOADED", "AutreAddon")
check(NanShieldForeverDB == nil, "ignore ADDON_LOADED d'un autre addon")
fire("ADDON_LOADED", "NanShieldForever")
local db = NanShieldForeverDB
check(type(db) == "table", "SavedVariables initialisees")
local N = 40   -- segments par defaut
check(db.segments == N and db.curve == 15 and db.autoMax == true, "valeurs par defaut")
check(holder.events.UNIT_ABSORB_AMOUNT_CHANGED, "evenement UNIT_ABSORB_AMOUNT_CHANGED")
-- Hors déplacement, aucun cadre visible ne doit capter la souris (sinon la
-- caméra ne tourne plus là où est l'arc).
local function mouseCatchers()
    local n = 0
    for _, f in ipairs(frames) do
        if f ~= UIParent and f.mouse and f:IsShown() then n = n + 1 end
    end
    return n
end
check(not holder:IsMouseEnabled() and mouseCatchers() == 0, "souris libre au chargement, " .. mouseCatchers())

local textGate = ns.textGate
local function visible()
    local list = {}
    for _, s in ipairs(ns.segments) do if s:IsShown() then list[#list + 1] = s end end
    return list
end
local function lit()
    local n = 0
    for i, s in ipairs(visible()) do
        local fill = s:Fill()
        check(fill == 0 or fill == 1, "segment " .. i .. " vide ou plein (" .. fill .. ")")
        if fill == 1 then n = n + 1 end
    end
    return n
end
local function textShown() return textGate:IsShown() and textGate:Fill() == 1 end

-- Les chevrons ont la texture, le blend et des coordonnees tournees.
check(#visible() == N, "N segments visibles, " .. #visible())
local chevrons = 0
for _, t in ipairs(textures) do
    if t.path and t.path:find("NanShieldForever\\media\\target_indicator_glow.tga", 1, true) then
        chevrons = chevrons + 1
        check(t.blend == "ADD" and #t.coords == 8 and t.wrapH == "CLAMP", "chevron ADD, 8 texcoords, CLAMP")
        check(math.abs(t.color[1] - 0.949) < 0.001, "couleur creme")
    end
end
check(chevrons == N, "N chevrons, trouve " .. chevrons)
check(#fonts == 1 and fonts[1].font == "Fonts\\ARIALN.TTF" and fonts[1].size == 20, "police Arial Narrow 20")
local p = holder.points[#holder.points]
check(p and p[4] == 100 and p[5] == 30, "position d'origine +100 +30")

-- Hors combat : le pic devient le maximum.
absorb = 389; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(lit() == N, "bouclier neuf : N segments, trouve " .. lit())
do
    -- Avec 40 segments, le chiffre reste sous le premier chevron.
    local tp, sp = textGate.points[#textGate.points], ns.segments[1].points[#ns.segments[1].points]
    check(tp[5] < sp[5] - 10, "chiffre sous le premier chevron")
end
check(textShown(), "chiffre visible")
check(db.max == 389, "maximum appris = 389")

local function expected(v, m, n) n = n or N; if v <= 0 then return 0 end return math.min(n, math.ceil(v / m * n)) end
for _, v in ipairs({ 389, 300, 253, 194, 100, 20, 19, 1, 0 }) do
    absorb = v; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    check(lit() == expected(v, 389), ("hors combat %d : %d segments attendus, %d"):format(v, expected(v, 389), lit()))
end
check(not textShown(), "chiffre cache a 0")
absorb = 253; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(fonts[1].text == "253", "texte 253, trouve " .. tostring(fonts[1].text))
absorb = 0; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")

-- En combat : valeurs secretes, le maximum reste le dernier connu.
absorb = 389; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
inCombat = true
for _, v in ipairs({ 389, 250, 120, 1, 0, 500 }) do
    absorb = v
    local ok, err = pcall(fire, "UNIT_ABSORB_AMOUNT_CHANGED", "player")
    check(ok, "combat " .. v .. " sans erreur : " .. tostring(err))
    check(lit() == expected(v, 389), ("combat %d : %d segments attendus, %d"):format(v, expected(v, 389), lit()))
    check(textShown() == (v > 0), "chiffre en combat " .. v)
end
inCombat = false
absorb = 0; fire("PLAYER_REGEN_ENABLED")
check(lit() == 0, "fin de combat sans bouclier : rien d'allume")

-- Nouveau bouclier plus petit : il redevient 100 %.
absorb = 200; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(lit() == N, "petit bouclier neuf plein")
absorb = 100; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(lit() == N / 2, "moitie du petit bouclier, " .. lit())

-- Commandes.
SlashCmdList.NANSHIELDFOREVER("max 1000")
check(db.autoMax == false and db.max == 1000, "max fixe")
check(lit() == expected(100, 1000), "100/1000, " .. lit())
check(holder.strata == "MEDIUM", "strate normale")
SlashCmdList.NANSHIELDFOREVER("test")
check(lit() == expected(650, 1000), "mode test 65 %, " .. lit())
check(holder.strata == "FULLSCREEN_DIALOG", "test au-dessus des options")
now = now + 11; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
check(lit() == expected(100, 1000), "fin du mode test")
check(holder.strata == "MEDIUM", "strate normale apres le test")
SlashCmdList.NANSHIELDFOREVER("move")
check(holder.bg and holder.bg:IsShown(), "fond bleu en deplacement")
check(holder:IsMouseEnabled(), "souris active en deplacement")
check(ns.moveHint:IsShown() and ns.moveButton:IsShown(), "consigne et bouton Valider affiches")
holder.scripts.OnDragStop(holder)
check(db.pos and db.pos[1] == 100 and db.pos[2] == 100, "position sauvee apres glisser")
SlashCmdList.NANSHIELDFOREVER("move")
check(not holder.bg:IsShown(), "fond bleu cache apres verrouillage")
check(not ns.moveHint:IsShown() and not ns.moveButton:IsShown(), "consigne et bouton caches apres verrouillage")
SlashCmdList.NANSHIELDFOREVER("move")
ns.moveButton.scripts.OnClick(ns.moveButton)
check(not ns.IsMoving() and not ns.moveButton:IsShown(), "bouton Valider verrouille")
check(mouseCatchers() == 0, "souris libre apres verrouillage, " .. mouseCatchers())
SlashCmdList.NANSHIELDFOREVER("max")
check(db.autoMax == true, "max sans nombre : retour en automatique")
SlashCmdList.NANSHIELDFOREVER("reset")
check(db.pos == nil, "reset de la position")

if mode == "settings" then
    check(category and category.name == "NanShield Forever", "categorie Options > AddOns")
    check(#widgets == 8, "8 reglages Blizzard, trouve " .. #widgets)
    SlashCmdList.NANSHIELDFOREVER("")
    check(opened == 42, "/nanshield ouvre la page d'options")

    -- Forme de l'arc.
    absorb = 100; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    registered.segments:SetValue(10)
    check(#visible() == 10, "10 segments visibles, " .. #visible())
    absorb = 50; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    check(lit() == 5, "50/100 sur 10 segments : 5, " .. lit())
    for i = 11, 20 do check(ns.segments[i]:Fill() == 0, "segment cache " .. i .. " eteint") end
    registered.segments:SetValue(100)
    check(#visible() == 100 and lit() == 50, "100 segments : 50 allumes, " .. lit())
    registered.segments:SetValue(20)
    local tp = textGate.points[#textGate.points]
    check(math.abs(tp[4] + 10) < 1e-6 and math.abs(tp[5] + 80) < 1e-6, "chiffre a (-10, -80) avec 20 segments")
    local before = table.concat(ns.segments[1].tex.coords, ",")
    registered.curve:SetValue(90)
    check(table.concat(ns.segments[1].tex.coords, ",") ~= before, "la courbure tourne les chevrons")
    registered.direction:SetValue(2)
    registered.rotation:SetValue(-45)
    check(lit() == 10, "apres changements de forme : 10 sur 20, " .. lit())

    -- Apparence.
    registered.scale:SetValue(200)
    check(holder.scale == 2, "taille 200 %")
    p = holder.points[#holder.points]
    check(p[4] == 50 and p[5] == 15, "position conservee a 200 % (offsets divises)")
    registered.alpha:SetValue(50)
    check(holder.alpha == 0.5, "opacite 50 %")
    registered.showText:SetValue(false)
    check(not textGate:IsShown(), "chiffre masque")
    registered.showText:SetValue(true)
    buttons[L.color]()
    ColorPickerFrame.info.swatchFunc()
    check(ns.segments[1].tex.color[1] == 1 and ns.segments[1].tex.color[2] == 0, "couleur choisie")
    ColorPickerFrame.info.cancelFunc({ r = 0, g = 1, b = 0 })
    check(fonts[1].color[2] == 1, "annulation de la couleur")
    buttons[L.colorReset]()
    check(db.color == nil, "couleur d'origine")

    -- Maximum.
    absorb = 400; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
    buttons[L.fixMax]()
    check(db.max == 400 and registered.autoMax:GetValue() == false, "maximum fixe au bouclier actuel")
    inCombat = true
    buttons[L.fixMax]()
    check(printed[#printed] == L.fixMaxNone, "pas de maximum en combat")
    inCombat = false
    SlashCmdList.NANSHIELDFOREVER("max 800")
    check(registered.autoMax:GetValue() == false and db.max == 800, "commande max met la case a jour")

    -- Position et test.
    opened = nil
    buttons[L.move]()
    check(ns.IsMoving() and not SettingsPanel.shown, "deplacement : options fermees")
    check(holder.strata == "FULLSCREEN_DIALOG", "arc au premier plan en deplacement")
    holder.scripts.OnMouseUp(holder, "LeftButton")
    check(ns.IsMoving(), "clic gauche ne verrouille pas")
    holder.scripts.OnMouseUp(holder, "RightButton")
    check(not ns.IsMoving() and opened == 42, "clic droit : verrouille et rouvre les options")
    check(holder.strata == "MEDIUM", "strate normale apres verrouillage")
    opened = nil
    SlashCmdList.NANSHIELDFOREVER("move"); SlashCmdList.NANSHIELDFOREVER("move")
    check(opened == nil, "move en commande ne rouvre pas les options")
    db.pos = { 10, 10 }
    buttons[L.resetPos]()
    check(db.pos == nil, "position d'origine")
    buttons[L.test]()
    check(lit() == expected(650, 1000, 20), "bouton test 65 %, " .. lit())

    -- Bouton « Par defaut » de Blizzard.
    db.color = { 1, 0, 0 }; db.pos = { 1, 2 }
    evcb["Settings.CategoryDefaulted"](nil, category)
    check(db.color == nil and db.pos == nil and db.max == nil, "par defaut : couleur, position et maximum")
else
    SlashCmdList.NANSHIELDFOREVER("")
    check(printed[#printed]:find("/nanshield"), "sans page d'options : aide affichee")
end

io.write(failures == 0 and ("mock Forever (" .. mode .. ") OK\n") or ("echecs : " .. failures .. "\n"))
os.exit(failures == 0 and 0 or 1)
