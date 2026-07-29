local ADDON_NAME = "BlaineCompAInionControl"
local DISPLAY_NAME = "blAIne CompAInion Control"
local PANEL_NAME = "BlaineCompAInionControlPanel"
local SUMMON_COMMAND = ".cs"
local DISMISS_COMMAND = ".cd"

local DEFAULT_POSITION = {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = 80,
}

local VALID_POINTS = {
    TOPLEFT = true,
    TOP = true,
    TOPRIGHT = true,
    LEFT = true,
    CENTER = true,
    RIGHT = true,
    BOTTOMLEFT = true,
    BOTTOM = true,
    BOTTOMRIGHT = true,
}

local db
local panel
local settingsValueTexts = {}

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99" .. DISPLAY_NAME .. ":|r " .. message)
end

local function Round(value)
    if value >= 0 then
        return math.floor(value + 0.5)
    end

    return math.ceil(value - 0.5)
end

local function SanitizePosition()
    if not VALID_POINTS[db.point] then
        db.point = DEFAULT_POSITION.point
    end

    if not VALID_POINTS[db.relativePoint] then
        db.relativePoint = DEFAULT_POSITION.relativePoint
    end

    if type(db.x) ~= "number" then
        db.x = DEFAULT_POSITION.x
    end

    if type(db.y) ~= "number" then
        db.y = DEFAULT_POSITION.y
    end

    if type(db.positionCustomized) ~= "boolean" then
        db.positionCustomized = false
    end
end

local function InitializeSavedVariables()
    if type(BlaineCompAInionControlDB) ~= "table" then
        BlaineCompAInionControlDB = {}
    end

    db = BlaineCompAInionControlDB

    if type(db.shown) ~= "boolean" then
        db.shown = true
    end

    SanitizePosition()
end

local function FormatOffset(value)
    value = Round(value)

    if value >= 0 then
        return "+" .. value
    end

    return tostring(value)
end

-- Future server-synchronized companion settings can be added as rows here
-- after an authoritative server-to-addon protocol exists.
local SETTINGS_ROWS = {
    {
        label = "Panel visibility",
        getValue = function()
            if db.shown then
                return "Shown"
            end

            return "Hidden"
        end,
    },
    {
        label = "Panel position",
        getValue = function()
            if db.positionCustomized then
                return "Customized"
            end

            return "Default"
        end,
    },
    {
        label = "Saved anchor",
        getValue = function()
            return db.point .. "/" .. db.relativePoint .. " (" ..
                FormatOffset(db.x) .. ", " .. FormatOffset(db.y) .. ")"
        end,
    },
    {
        label = "Summon command",
        getValue = function()
            return SUMMON_COMMAND
        end,
    },
    {
        label = "Dismiss command",
        getValue = function()
            return DISMISS_COMMAND
        end,
    },
}

local function UpdateSettingsDisplay()
    if not db then
        return
    end

    for index, setting in ipairs(SETTINGS_ROWS) do
        local valueText = settingsValueTexts[index]
        if valueText then
            valueText:SetText(setting.getValue())
        end
    end
end

local function ApplySavedPosition()
    panel:ClearAllPoints()
    panel:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
end

local function SavePanelPosition()
    local point, _, relativePoint, x, y = panel:GetPoint(1)

    db.point = point
    db.relativePoint = relativePoint
    db.x = Round(x)
    db.y = Round(y)
    db.positionCustomized = true

    UpdateSettingsDisplay()
end

local function SetPanelShown(shouldShow)
    db.shown = shouldShow and true or false
    UpdateSettingsDisplay()

    if db.shown then
        panel:Show()
    else
        panel:Hide()
    end

    UpdateSettingsDisplay()
end

local function TogglePanel()
    SetPanelShown(not panel:IsShown())
end

local function ResetPanel()
    db.point = DEFAULT_POSITION.point
    db.relativePoint = DEFAULT_POSITION.relativePoint
    db.x = DEFAULT_POSITION.x
    db.y = DEFAULT_POSITION.y
    db.positionCustomized = false

    ApplySavedPosition()
    SetPanelShown(true)
    UpdateSettingsDisplay()
    Print("Panel position reset to the default.")
end

local function SendServerCommand(command, action)
    SendChatMessage(command, "SAY")
    Print(action .. " request sent (" .. command .. ").")
end

local function AddTooltip(frame, title, description)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function CreatePanel()
    panel = CreateFrame("Frame", PANEL_NAME, UIParent)
    panel:SetWidth(370)
    panel:SetHeight(258)
    panel:SetFrameStrata("DIALOG")
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetClampedToScreen(true)
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 32,
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    panel:SetBackdropColor(0.08, 0.08, 0.08, 0.96)
    panel:SetBackdropBorderColor(0.55, 0.45, 0.25, 1)

    panel:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePanelPosition()
    end)
    panel:SetScript("OnShow", function()
        db.shown = true
        UpdateSettingsDisplay()
    end)
    panel:SetScript("OnHide", function()
        db.shown = false
        UpdateSettingsDisplay()
    end)

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", panel, "TOP", 0, -16)
    title:SetText(DISPLAY_NAME)

    local subtitle = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOP", title, "BOTTOM", 0, -4)
    subtitle:SetText("Server command controls")
    subtitle:SetTextColor(0.75, 0.75, 0.75)

    local closeButton = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -3)
    closeButton:SetScript("OnClick", function()
        SetPanelShown(false)
    end)
    AddTooltip(closeButton, "Hide panel", "Show it again with /cai show or /cai toggle.")

    local summonButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    summonButton:SetWidth(145)
    summonButton:SetHeight(24)
    summonButton:SetPoint("TOPLEFT", panel, "TOPLEFT", 34, -60)
    summonButton:SetText("Summon")
    summonButton:SetScript("OnClick", function()
        SendServerCommand(SUMMON_COMMAND, "Summon")
    end)
    AddTooltip(summonButton, "Summon", "Sends the server command " .. SUMMON_COMMAND .. ".")

    local dismissButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    dismissButton:SetWidth(145)
    dismissButton:SetHeight(24)
    dismissButton:SetPoint("LEFT", summonButton, "RIGHT", 12, 0)
    dismissButton:SetText("Dismiss")
    dismissButton:SetScript("OnClick", function()
        SendServerCommand(DISMISS_COMMAND, "Dismiss")
    end)
    AddTooltip(dismissButton, "Dismiss", "Sends the server command " .. DISMISS_COMMAND .. ".")

    local settingsFrame = CreateFrame("Frame", nil, panel)
    settingsFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -101)
    settingsFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 16)
    settingsFrame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    settingsFrame:SetBackdropColor(0, 0, 0, 0.35)
    settingsFrame:SetBackdropBorderColor(0.35, 0.35, 0.35, 0.8)

    local settingsTitle = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    settingsTitle:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 10, -9)
    settingsTitle:SetText("Current Settings")

    for index, setting in ipairs(SETTINGS_ROWS) do
        local yOffset = -31 - ((index - 1) * 21)

        local labelText = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        labelText:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 10, yOffset)
        labelText:SetWidth(105)
        labelText:SetJustifyH("LEFT")
        labelText:SetText(setting.label .. ":")
        labelText:SetTextColor(0.7, 0.7, 0.7)

        local valueText = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valueText:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 119, yOffset)
        valueText:SetPoint("TOPRIGHT", settingsFrame, "TOPRIGHT", -10, yOffset)
        valueText:SetJustifyH("LEFT")
        valueText:SetTextColor(1, 0.82, 0)

        settingsValueTexts[index] = valueText
    end

    tinsert(UISpecialFrames, PANEL_NAME)
end

local function ShowHelp()
    Print("Commands: /cai show, hide, toggle, reset, help")
    Print("Using /cai without a subcommand toggles the panel.")
end

SLASH_BLAINECOMPAINIONCONTROL1 = "/cai"
SlashCmdList.BLAINECOMPAINIONCONTROL = function(message)
    local command = string.lower((message or ""):match("^%s*(.-)%s*$"))

    if command == "" or command == "toggle" then
        TogglePanel()
    elseif command == "show" then
        SetPanelShown(true)
    elseif command == "hide" then
        SetPanelShown(false)
    elseif command == "reset" then
        ResetPanel()
    elseif command == "help" then
        ShowHelp()
    else
        Print("Unknown subcommand: " .. command)
        ShowHelp()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, loadedAddon)
    if event ~= "ADDON_LOADED" or loadedAddon ~= ADDON_NAME then
        return
    end

    InitializeSavedVariables()
    CreatePanel()
    ApplySavedPosition()
    UpdateSettingsDisplay()
    SetPanelShown(db.shown)

    self:UnregisterEvent("ADDON_LOADED")
end)
