-- NanShield Forever : portage non officiel pour WoW Forever de la WeakAura
-- « nanShield Classic Era » (https://wago.io/6HHBMDHTD), sans WeakAuras.
--
-- Des chevrons (texture target_indicator_glow de WeakAuras, blend ADD) posés en
-- arc à droite du personnage ; le segment i s'allume quand le bouclier dépasse
-- (i-1)/N du maximum, comme le ceil() de l'aura. Le chiffre du bouclier est
-- affiché sous l'arc en Arial Narrow, la police des chiffres du jeu.
--
-- En combat, Forever rend la valeur du bouclier « secrète » : on ne peut ni la
-- comparer ni calculer avec. Chaque segment est donc piloté par une StatusBar
-- invisible dont la plage est [seuil, seuil + epsilon] : SetValue accepte la
-- valeur secrète, la barre est vide ou pleine, et un cadre qui découpe ses
-- enfants, ancré sur le remplissage, montre ou cache le chevron.

local ADDON, ns = ...
local L = ns.L
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
local TEXTURE = MEDIA .. "target_indicator_glow.tga"
local FONT = "Fonts\\ARIALN.TTF" -- police du jeu : Forced Square n'est pas redistribuable
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- Réglages de l'aura d'origine (groupe, région Segment, région Text) : ce sont
-- les valeurs par défaut des options.
ns.DEFAULTS = {
    segments = 40,   -- « Segments » (3 à 100) ; l'aura en a 20, 40 choisi par l'auteur
    curve = 15,      -- « Curve » (1 à 360 degrés)
    rotation = 0,    -- « Rotation » (-180 à 180)
    direction = 1,   -- « Direction » : 1 antihoraire, 2 horaire
    scale = 100,     -- en %
    alpha = 100,     -- en %
    showText = true,
    autoMax = true,
}
ns.DEFAULT_COLOR = { 0.94901960784314, 0.89411764705882, 0.56078431372549 } -- école « All »
local SEG_W, SEG_H = 50, 25
local GROUP_X, GROUP_Y = 100, 30
local TEXT_X, TEXT_Y, TEXT_SIZE = -10, -80, 20
local EPSILON = 0.001
local DEFAULT_MAX = 1000
local MAX_SEGMENTS = 100

local issecret = issecretvalue or function() return false end
local sin, cos, rad, ceil, floor, abs, max = math.sin, math.cos, math.rad, math.ceil, math.floor, math.abs, math.max
local function dsin(d) return sin(rad(d)) end
local function dcos(d) return cos(rad(d)) end

local db

-- Positions et rotations : copie du customGrow du groupe et de aura_env:rotate().
local function SegmentGeometry(i, n, curve, direction, rotationOffset)
    local sign = -(direction - 1.5) * 2
    local base = rotationOffset + direction * 180
    local rotation = base + sign * (curve / (n - 1)) * (i - (n + 1) / 2)
    local offset, distance = 9 / 64, 18 / 64
    local angle = rotation - direction * 180
    local s, c = dsin(angle), dcos(angle)
    local sb, cb = dsin(base + (direction - 1) * 180), dcos(base + (direction - 1) * 180)
    local da = curve / (n - 1)
    local radius = 0.5 * SEG_W * distance / dsin(da / 2)
    local x = c * radius + s * SEG_W * offset * (direction - 1.5) * 2 + radius * cb
    local y = s * radius * SEG_H / SEG_W - c * SEG_H * offset * (direction - 1.5) * 2 + radius * SEG_H / SEG_W * sb
    return x, y, rotation
end
ns.SegmentGeometry = SegmentGeometry

-- Écart entre le premier chevron et le chiffre dans l'aura d'origine.
local TEXT_DX, TEXT_DY
do
    local x1, y1 = SegmentGeometry(1, 20, 15, 1, 0)
    TEXT_DX, TEXT_DY = TEXT_X - x1, TEXT_Y - y1
end

-- Coordonnées de texture tournées, comme GetRotatedPoints de WeakAuras avec
-- « rotate » coché (l'image est réduite de racine de 2 pour tourner sans rogner).
local function RotatedTexCoord(degrees)
    local a = rad(135 - degrees)
    local vx, vy = cos(a), sin(a)
    return 0.5 + vx, 0.5 - vy, 0.5 - vy, 0.5 - vx, 0.5 + vy, 0.5 + vx, 0.5 - vx, 0.5 + vy
end

-- Une StatusBar invisible vide ou pleine, et un cadre qui ne montre ses enfants
-- que dans la partie remplie.
local function NewGate(parent, w, h)
    local gate = CreateFrame("StatusBar", nil, parent)
    gate:SetSize(w, h)
    gate:SetStatusBarTexture(WHITE)
    gate:SetStatusBarColor(0, 0, 0, 0)
    gate:SetMinMaxValues(0, EPSILON)
    gate:SetValue(0)
    local clip = CreateFrame("Frame", nil, gate)
    clip:SetClipsChildren(true)
    clip:SetPoint("TOPLEFT", gate:GetStatusBarTexture(), "TOPLEFT")
    clip:SetPoint("BOTTOMRIGHT", gate:GetStatusBarTexture(), "BOTTOMRIGHT")
    gate.clip = clip
    return gate
end

local holder = CreateFrame("Frame", "NanShieldForeverFrame", UIParent)
holder:SetSize(SEG_W + 20, 180)
holder:SetFrameStrata("MEDIUM")

-- Pendant un test ou un déplacement, l'arc passe au-dessus de la fenêtre
-- d'options de Blizzard, qui occupe le centre de l'écran.
local function SetOnTop(on)
    holder:SetFrameStrata(on and "FULLSCREEN_DIALOG" or "MEDIUM")
end
holder:SetClampedToScreen(true)
holder:SetMovable(true)
ns.holder = holder

local segments = {}
local function GetSegment(i)
    local gate = segments[i]
    if gate then return gate end
    gate = NewGate(holder, SEG_W, SEG_H)
    local tex = gate.clip:CreateTexture(nil, "ARTWORK")
    tex:SetTexture(TEXTURE, "CLAMP", "CLAMP")
    tex:SetAllPoints(gate)
    tex:SetBlendMode("ADD")
    gate.tex = tex
    segments[i] = gate
    return gate
end
ns.segments = segments

local textGate = NewGate(holder, 200, TEXT_SIZE + 12)
local text = textGate.clip:CreateFontString(nil, "OVERLAY")
text:SetFont(FONT, TEXT_SIZE, "OUTLINE")
text:SetShadowColor(0, 0, 0, 1)
text:SetShadowOffset(1, -1)
text:SetJustifyH("CENTER")
text:SetPoint("CENTER", textGate, "CENTER")
ns.textGate, ns.text = textGate, text

local count = 0      -- segments affichés
local currentMax     -- maximum des seuils posés

local function Clamp(v, lo, hi, default)
    v = tonumber(v)
    if not v then return default end
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

-- Place les segments selon les options (forme de l'arc).
local function Layout()
    local n = floor(Clamp(db.segments, 3, MAX_SEGMENTS, ns.DEFAULTS.segments))
    local curve = Clamp(db.curve, 1, 360, ns.DEFAULTS.curve)
    local direction = db.direction == 2 and 2 or 1
    local rotation = Clamp(db.rotation, -180, 180, ns.DEFAULTS.rotation)
    local w, h = SEG_W, SEG_H
    -- Le chiffre suit le premier chevron (le bas de l'arc par défaut), au même
    -- écart que dans l'aura : (-10, -80) pour ses 20 segments.
    local x1, y1 = SegmentGeometry(1, n, curve, direction, rotation)
    textGate:ClearAllPoints()
    textGate:SetPoint("CENTER", holder, "CENTER", x1 + TEXT_DX, y1 + TEXT_DY)
    for i = 1, n do
        local x, y, rot = SegmentGeometry(i, n, curve, direction, rotation)
        local gate = GetSegment(i)
        gate:ClearAllPoints()
        gate:SetPoint("CENTER", holder, "CENTER", x, y)
        gate.tex:SetTexCoord(RotatedTexCoord(rot))
        gate:Show()
        w = max(w, 2 * abs(x) + SEG_W)
        h = max(h, 2 * abs(y) + SEG_H)
    end
    for i = n + 1, #segments do
        segments[i]:Hide()
        segments[i]:SetValue(0)
    end
    count = n
    currentMax = nil
    holder:SetSize(w, h)
end

-- Couleur, opacité, taille, chiffre.
local function Style()
    local c = db.color or ns.DEFAULT_COLOR
    for _, gate in ipairs(segments) do gate.tex:SetVertexColor(c[1], c[2], c[3], 1) end
    text:SetTextColor(c[1], c[2], c[3], 1)
    holder:SetAlpha(Clamp(db.alpha, 0, 100, 100) / 100)
    holder:SetScale(Clamp(db.scale, 25, 300, 100) / 100)
    textGate:SetShown(db.showText ~= false)
end

local function SetThresholds(maxValue)
    if maxValue == currentMax then return end
    currentMax = maxValue
    for i = 1, count do
        local low = (i - 1) * maxValue / count
        segments[i]:SetMinMaxValues(low, low + EPSILON)
    end
end

local function Show(value)
    for i = 1, count do segments[i]:SetValue(value) end
    textGate:SetValue(value)
    text:SetFormattedText("%d", value)
end

-- Maximum (100 %). L'aura d'origine additionne la valeur initiale de chaque
-- bouclier, ce qui demande des calculs impossibles sur des valeurs secrètes.
-- En mode automatique, on apprend le pic du bouclier tant que la valeur est
-- lisible (hors combat) ; en combat on garde le dernier maximum connu.
local peak = 0
local testUntil

local function Update()
    if not db then return end
    if testUntil then
        if GetTime() < testUntil then
            SetThresholds(db.max or DEFAULT_MAX)
            Show(ceil((db.max or DEFAULT_MAX) * 0.65))
            return
        end
        testUntil = nil
        SetOnTop(holder.moving)
    end
    local value = UnitGetTotalAbsorbs("player")
    if not value then value = 0 end
    if not issecret(value) then
        if value <= 0 then
            peak = 0
        elseif value > peak then
            peak = value
            if db.autoMax then db.max = peak end
        end
        value = ceil(value)
    end
    local maxValue = db.max or DEFAULT_MAX
    if db.autoMax and peak > 0 then maxValue = peak end
    SetThresholds(maxValue)
    Show(value)
end
ns.Update = Update

-- Valeur lisible du bouclier, ou nil en combat.
function ns.ReadableAbsorb()
    local value = UnitGetTotalAbsorbs("player")
    if value and not issecret(value) then return ceil(value) end
end

function ns.Refresh()
    if not db then return end
    Layout()
    Style()
    ns.ApplyPosition()
    Update()
end

function ns.Test(seconds)
    testUntil = GetTime() + (seconds or 10)
    SetOnTop(true)
    C_Timer.After((seconds or 10) + 0.05, Update)
    Update()
end

-- Position : décalage du centre de l'arc par rapport au centre de l'écran, en
-- unités de l'écran (indépendant de la taille choisie).
function ns.ApplyPosition()
    local s = holder:GetScale()
    local p = db.pos
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "CENTER", (p and p[1] or GROUP_X) / s, (p and p[2] or GROUP_Y) / s)
end

function ns.ResetPosition()
    db.pos = nil
    ns.ApplyPosition()
end

-- Pendant le déplacement : une consigne au-dessus de l'arc et un bouton
-- « Valider » sous le chiffre.
local moveHint, moveButton
local function MoveHelpers()
    if moveHint then return end
    moveHint = CreateFrame("Frame", nil, UIParent)
    moveHint:SetFrameStrata("FULLSCREEN_DIALOG")
    moveHint:SetSize(300, 20)
    moveHint:SetPoint("BOTTOM", holder, "TOP", 0, 8)
    local label = moveHint:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    label:SetText(L.moveHint)
    moveButton = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
    moveButton:SetFrameStrata("FULLSCREEN_DIALOG")
    moveButton:SetSize(110, 24)
    moveButton:SetPoint("TOP", textGate, "BOTTOM", 0, -4)
    moveButton:SetText(L.validate)
    moveButton:SetScript("OnClick", function()
        ns.SetMoving(false)
        print(L.chatLocked)
    end)
    ns.moveHint, ns.moveButton = moveHint, moveButton
end

function ns.SetMoving(on)
    holder:EnableMouse(on)
    SetOnTop(on)
    if on then MoveHelpers() end
    if moveHint then
        moveHint:SetShown(on)
        moveButton:SetShown(on)
    end
    if on then
        holder.bg = holder.bg or holder:CreateTexture(nil, "BACKGROUND")
        holder.bg:SetAllPoints()
        holder.bg:SetColorTexture(0.2, 0.6, 1, 0.3)
        holder.bg:Show()
        testUntil = GetTime() + 3600
    else
        if holder.bg then holder.bg:Hide() end
        testUntil = nil
    end
    holder.moving = on
    Update()
    if not on and ns.reopenOptions then
        ns.reopenOptions = nil
        if ns.OpenOptions then ns.OpenOptions() end
    end
end

function ns.IsMoving() return holder.moving == true end

function ns.SetFixedMax(n)
    db.max = floor(n)
    ns.SetOption("autoMax", false)
    currentMax = nil
    Update()
end

function ns.ForgetMax()
    db.max, peak, currentMax = nil, 0, nil
    Update()
end

-- Change une option ; le panneau remplace cette fonction pour passer par les
-- réglages Blizzard (cases et curseurs à jour).
function ns.SetOption(key, value)
    db[key] = value
    ns.Refresh()
end

holder:RegisterForDrag("LeftButton")
holder:SetScript("OnDragStart", function(self) self:StartMoving() end)
-- Clic droit sur l'arc en déplacement : verrouille (et rouvre les options si
-- le déplacement a été lancé depuis elles).
holder:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and holder.moving then
        ns.SetMoving(false)
        print(L.chatLocked)
    end
end)
holder:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local s = self:GetScale()
    local cx, cy = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    -- GetCenter est dans l'échelle propre de chaque cadre ; on ramène le
    -- centre de l'arc dans les unités de UIParent.
    db.pos = { floor(cx * s - ux + 0.5), floor(cy * s - uy + 0.5) }
    ns.ApplyPosition()
end)
-- RegisterForDrag et les scripts de souris activent la souris du cadre : sans
-- ça, le rectangle de l'arc avalerait les clics (caméra, ciblage) hors
-- déplacement. Seul ns.SetMoving(true) la rallume.
holder:EnableMouse(false)

holder:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        NanShieldForeverDB = NanShieldForeverDB or {}
        db = NanShieldForeverDB
        ns.db = db
        for k, v in pairs(ns.DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        if type(db.pos) == "table" and type(db.pos[1]) ~= "number" then db.pos = nil end
        ns.Refresh()
        holder:UnregisterEvent("ADDON_LOADED")
        holder:RegisterUnitEvent("UNIT_ABSORB_AMOUNT_CHANGED", "player")
        holder:RegisterEvent("PLAYER_ENTERING_WORLD")
        holder:RegisterEvent("PLAYER_REGEN_ENABLED")
        if ns.BuildOptions then
            xpcall(ns.BuildOptions, geterrorhandler and geterrorhandler() or print)
        end
        return
    end
    Update()
end)
holder:RegisterEvent("ADDON_LOADED")

SLASH_NANSHIELDFOREVER1 = "/nanshield"
SLASH_NANSHIELDFOREVER2 = "/nshield"
SlashCmdList.NANSHIELDFOREVER = function(msg)
    if not db then return end
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "test" then
        ns.Test(10)
        print(L.chatTest)
    elseif cmd == "move" then
        ns.SetMoving(not ns.IsMoving())
        print(ns.IsMoving() and L.chatMoving or L.chatLocked)
    elseif cmd == "reset" then
        ns.ResetPosition()
        ns.ForgetMax()
        print(L.chatReset)
    elseif cmd == "max" then
        local n = tonumber(arg)
        if n and n > 0 then
            ns.SetFixedMax(n)
            print(L.chatMax:format(db.max))
        else
            ns.SetOption("autoMax", true)
            print(L.chatAuto)
        end
    elseif cmd == "" and ns.OpenOptions and ns.OpenOptions() then
        return
    else
        print(L.chatHelp)
    end
end
