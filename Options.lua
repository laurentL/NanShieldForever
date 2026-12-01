-- Page de NanShield Forever dans Options → AddOns, faite avec les contrôles de
-- Blizzard (Settings.RegisterVerticalLayoutCategory, comme LFGForever et
-- BugSack sur ce client). Construite à ADDON_LOADED par NanShieldForever.lua,
-- quand la table sauvegardée existe.
local ADDON, ns = ...
local L = ns.L

local VAR_PREFIX = "NanShieldForever_"

function ns.BuildOptions()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then
        return
    end
    local db = ns.db
    local category, layout = Settings.RegisterVerticalLayoutCategory(L.title)
    local settings = {}

    local function Register(key, label, varType)
        local setting = Settings.RegisterAddOnSetting(category, VAR_PREFIX .. key, key, db,
            varType, label, ns.DEFAULTS[key])
        Settings.SetOnValueChangedCallback(VAR_PREFIX .. key, function() ns.Refresh() end)
        settings[key] = setting
        return setting
    end

    local function Slider(key, label, tip, lo, hi, step, suffix)
        local setting = Register(key, label, Settings.VarType.Number)
        local options = Settings.CreateSliderOptions(lo, hi, step)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v)
            return string.format("%d%s", v, suffix or "")
        end)
        Settings.CreateSlider(category, setting, options, tip)
    end

    local function Checkbox(key, label, tip)
        Settings.CreateCheckbox(category, Register(key, label, Settings.VarType.Boolean), tip)
    end

    local function Header(label)
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(label))
    end

    local function Button(label, buttonText, onClick, tip)
        layout:AddInitializer(CreateSettingsButtonInitializer(label, buttonText, onClick, tip, false))
    end

    -- Arc : les « Custom Options » de l'aura d'origine.
    Header(L.headerArc)
    Slider("segments", L.segments, L.segmentsTip, 3, 100, 1)
    Slider("curve", L.curve, L.curveTip, 1, 360, 1, "°")
    Slider("rotation", L.rotation, L.rotationTip, -180, 180, 1, "°")
    local direction = Register("direction", L.direction, Settings.VarType.Number)
    Settings.CreateDropdown(category, direction, function()
        local container = Settings.CreateControlTextContainer()
        container:Add(1, L.ccw)
        container:Add(2, L.cw)
        return container:GetData()
    end, L.directionTip)

    Header(L.headerLook)
    Slider("scale", L.scale, L.scaleTip, 25, 300, 5, " %")
    Slider("alpha", L.alpha, L.alphaTip, 0, 100, 5, " %")
    Checkbox("showText", L.showText, L.showTextTip)
    Button(L.color, L.colorButton, function()
        local c = db.color or ns.DEFAULT_COLOR
        if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c[1], g = c[2], b = c[3],
            hasOpacity = false,
            swatchFunc = function()
                local r, g, b = ColorPickerFrame:GetColorRGB()
                db.color = { r, g, b }
                ns.Refresh()
            end,
            cancelFunc = function(previous)
                if previous and previous.r then
                    db.color = { previous.r, previous.g, previous.b }
                else
                    db.color = { c[1], c[2], c[3] }
                end
                ns.Refresh()
            end,
        })
    end, L.colorTip)
    Button(L.colorReset, L.reset, function()
        db.color = nil
        ns.Refresh()
    end, L.colorResetTip)

    Header(L.headerMax)
    Checkbox("autoMax", L.autoMax, L.autoMaxTip)
    Button(L.fixMax, L.fixMaxButton, function()
        local value = ns.ReadableAbsorb()
        if value and value > 0 then
            ns.SetFixedMax(value)
            print(L.chatMax:format(value))
        else
            print(L.fixMaxNone)
        end
    end, L.fixMaxTip)

    Header(L.headerPosition)
    Button(L.move, L.moveButton, function()
        if ns.IsMoving() then
            ns.SetMoving(false)
            return
        end
        -- La fenêtre d'options couvre l'arc et ne se déplace pas : on la ferme
        -- le temps du déplacement, elle se rouvre au verrouillage (clic droit).
        if SettingsPanel and SettingsPanel:IsShown() then
            ns.reopenOptions = true
            HideUIPanel(SettingsPanel)
        end
        ns.SetMoving(true)
        print(L.chatMoving)
    end, L.moveTip)
    Button(L.resetPos, L.reset, ns.ResetPosition, L.resetPosTip)

    Header(L.headerTest)
    Button(L.test, L.testButton, function() ns.Test(10) end, L.testTip)

    -- Les options passent désormais par les réglages Blizzard, pour que la
    -- page reste à jour quand une commande les change.
    function ns.SetOption(key, value)
        if settings[key] then
            settings[key]:SetValue(value)
        else
            db[key] = value
        end
        ns.Refresh()
    end

    -- Le bouton « Par défaut » de Blizzard remet les réglages enregistrés ;
    -- on remet aussi couleur, position et maximum, qui n'en sont pas.
    local function ResetExtras()
        db.color, db.pos = nil, nil
        ns.ForgetMax()
        ns.Refresh()
    end
    if EventRegistry then
        EventRegistry:RegisterCallback("Settings.Defaulted", ResetExtras, category)
        EventRegistry:RegisterCallback("Settings.CategoryDefaulted", function(_, defaulted)
            if defaulted and defaulted.GetID and defaulted:GetID() == category:GetID() then
                ResetExtras()
            end
        end, category)
    end

    Settings.RegisterAddOnCategory(category)

    function ns.OpenOptions()
        Settings.OpenToCategory(category:GetID())
        return true
    end
end
