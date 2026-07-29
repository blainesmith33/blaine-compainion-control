local ADDON_NAME = "BlaineCompAInionControl"
local DISPLAY_NAME = "blAIne CompAInion Control"
local PANEL_NAME = "BlaineCompAInionControlPanel"
local SUMMON_COMMAND = ".cs"
local DISMISS_COMMAND = ".cd"
local MAX_ACCOUNT_MACRO_SLOTS = MAX_ACCOUNT_MACROS or 36
local MAX_CHARACTER_MACRO_SLOTS = MAX_CHARACTER_MACROS or 18

-- These are the state-changing/order commands verified by the server-module
-- command audit. Help, stance query, role, and profile are intentionally absent
-- because they only report information.
local ACTIONS = {
    {
        id = "summon",
        label = "Summon",
        command = SUMMON_COMMAND,
        macroName = "bCAI:Summon",
        macroBody = "/run SendChatMessage(\".cs\",\"SAY\");-- bCAI",
        tooltip = "Summons your companion.",
    },
    {
        id = "dismiss",
        label = "Dismiss",
        command = DISMISS_COMMAND,
        macroName = "bCAI:Dismiss",
        macroBody = "/run SendChatMessage(\".cd\",\"SAY\");-- bCAI",
        tooltip = "Dismisses your companion.",
    },
    {
        id = "attack",
        label = "Attack",
        command = ".compainion attack",
        macroName = "bCAI:Attack",
        macroBody = "/run SendChatMessage(\".compainion attack\",\"SAY\");-- bCAI",
        tooltip = "Orders the companion to attack your selected valid target.",
    },
    {
        id = "follow",
        label = "Follow",
        command = ".compainion follow",
        macroName = "bCAI:Follow",
        macroBody = "/run SendChatMessage(\".compainion follow\",\"SAY\");-- bCAI",
        tooltip = "Recalls the companion and temporarily suppresses reacquisition.",
    },
    {
        id = "passive",
        label = "Passive",
        command = ".compainion stance passive",
        macroName = "bCAI:Passive",
        macroBody = "/run SendChatMessage(\".compainion stance passive\",\"SAY\");-- bCAI",
        tooltip = "Sets the companion stance to Passive.",
    },
    {
        id = "defensive",
        label = "Defensive",
        command = ".compainion stance defensive",
        macroName = "bCAI:Defensive",
        macroBody = "/run SendChatMessage(\".compainion stance defensive\",\"SAY\");-- bCAI",
        tooltip = "Sets the companion stance to Defensive.",
    },
    {
        id = "aggressive",
        label = "Aggressive",
        command = ".compainion stance aggressive",
        macroName = "bCAI:Aggressive",
        macroBody = "/run SendChatMessage(\".compainion stance aggressive\",\"SAY\");-- bCAI",
        tooltip = "Sets the companion stance to Aggressive.",
    },
}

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
local macroReadyCount = 0
local macroWorkPending = false
local macroCombatDeferred = false
local UpdateSettingsDisplay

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

    if type(db.macros) ~= "table" then
        db.macros = {}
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

local function GetMacroCounts()
    local accountCount, characterCount = GetNumMacros()
    return accountCount or 0, characterCount or 0
end

local function GetMacroName(index)
    local name = GetMacroInfo(index)
    return name
end

local function IsManagedMacroName(action, name)
    if not name then
        return false
    end

    local tracked = db.macros[action.id]
    if type(tracked) == "table" and tracked.name == name then
        return true
    end

    return string.sub(name, 1, 5) == "bCAI:"
end

local function CheckManagedMacroAtIndex(action, index, scope)
    local name = GetMacroName(index)
    if not IsManagedMacroName(action, name) then
        return nil
    end

    if GetMacroBody(index) ~= action.macroBody then
        return nil
    end

    db.macros[action.id] = {
        name = name,
        scope = scope,
    }
    return index
end

local function FindManagedMacro(action)
    local accountCount, characterCount = GetMacroCounts()

    for index = 1, accountCount do
        local found = CheckManagedMacroAtIndex(action, index, "account")
        if found then
            return found
        end
    end

    for index = MAX_ACCOUNT_MACRO_SLOTS + 1,
        MAX_ACCOUNT_MACRO_SLOTS + characterCount do
        local found = CheckManagedMacroAtIndex(action, index, "character")
        if found then
            return found
        end
    end

    return nil
end

local function MacroNameInUse(candidate)
    local accountCount, characterCount = GetMacroCounts()
    local normalizedCandidate = string.lower(candidate)

    for index = 1, accountCount do
        local name = GetMacroName(index)
        if name and string.lower(name) == normalizedCandidate then
            return true
        end
    end

    for index = MAX_ACCOUNT_MACRO_SLOTS + 1,
        MAX_ACCOUNT_MACRO_SLOTS + characterCount do
        local name = GetMacroName(index)
        if name and string.lower(name) == normalizedCandidate then
            return true
        end
    end

    return false
end

local function FindAvailableMacroName(action)
    if not MacroNameInUse(action.macroName) then
        return action.macroName
    end

    for attempt = 2, 99 do
        local suffix = tostring(attempt)
        local baseLength = 15 - string.len(suffix)
        local candidate = string.sub(action.macroName, 1, baseLength) .. "-" .. suffix
        if not MacroNameInUse(candidate) then
            return candidate
        end
    end

    return nil
end

local function CreateManagedMacro(action)
    if InCombatLockdown() then
        macroWorkPending = true
        macroCombatDeferred = true
        return nil, "combat"
    end

    local existing = FindManagedMacro(action)
    if existing then
        return existing, "reused"
    end

    local macroName = FindAvailableMacroName(action)
    if not macroName then
        return nil, "names"
    end

    local accountCount, characterCount = GetMacroCounts()
    local perCharacter
    local scope

    if accountCount < MAX_ACCOUNT_MACRO_SLOTS then
        perCharacter = nil
        scope = "account"
    elseif characterCount < MAX_CHARACTER_MACRO_SLOTS then
        perCharacter = 1
        scope = "character"
    else
        return nil, "slots"
    end

    local succeeded, index = pcall(
        CreateMacro,
        macroName,
        1,
        action.macroBody,
        perCharacter
    )
    if not succeeded or not index or index == 0 then
        return nil, "create"
    end

    if GetMacroBody(index) ~= action.macroBody then
        return nil, "create"
    end

    db.macros[action.id] = {
        name = macroName,
        scope = scope,
    }
    return index, "created"
end

local function AreAllMacroSlotsFull()
    local accountCount, characterCount = GetMacroCounts()
    return accountCount >= MAX_ACCOUNT_MACRO_SLOTS and
        characterCount >= MAX_CHARACTER_MACRO_SLOTS
end

local function RefreshMacroStatus()
    if not db then
        return
    end

    local ready = 0
    for _, action in ipairs(ACTIONS) do
        if FindManagedMacro(action) then
            ready = ready + 1
        end
    end

    macroReadyCount = ready
    if UpdateSettingsDisplay then
        UpdateSettingsDisplay()
    end
end

local function EnsureAllManagedMacros(reportResults)
    if InCombatLockdown() then
        macroWorkPending = true
        macroCombatDeferred = true
        RefreshMacroStatus()
        if reportResults then
            Print("Macro creation is deferred until combat ends.")
        end
        return
    end

    local created = 0
    local missing = 0

    for _, action in ipairs(ACTIONS) do
        if not FindManagedMacro(action) then
            local _, result = CreateManagedMacro(action)
            if result == "created" then
                created = created + 1
            elseif result ~= "reused" then
                missing = missing + 1
            end
        end
    end

    macroWorkPending = missing > 0
    macroCombatDeferred = false
    RefreshMacroStatus()

    if reportResults and created > 0 then
        Print("Created " .. created .. " addon-managed action macro(s).")
    end

    if reportResults and missing > 0 then
        if AreAllMacroSlotsFull() then
            Print("Macro slots are full. Free a macro slot, then use /cai macros.")
        else
            Print("Some action macros could not be created; use /cai macros to retry.")
        end
    end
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
    {
        label = "Action macros",
        getValue = function()
            local status = macroReadyCount .. "/" .. #ACTIONS .. " ready"
            if macroReadyCount < #ACTIONS and AreAllMacroSlotsFull() then
                status = status .. " (slots full)"
            elseif macroWorkPending and InCombatLockdown() then
                status = status .. " (combat)"
            end

            return status
        end,
    },
}

UpdateSettingsDisplay = function()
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

local function HandleActionDrag(action)
    if InCombatLockdown() then
        macroWorkPending = true
        macroCombatDeferred = true
        RefreshMacroStatus()
        Print("Action macros cannot be created or picked up during combat.")
        return
    end

    local macroIndex, result = CreateManagedMacro(action)
    RefreshMacroStatus()

    if macroIndex then
        PickupMacro(macroIndex)
        return
    end

    macroWorkPending = true
    if result == "slots" then
        Print("Macro slots are full. Free a slot, then drag again or use /cai macros.")
    else
        Print("The " .. action.label .. " macro could not be prepared.")
    end
end

local function CreateActionButton(action, width, xOffset, yOffset)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetWidth(width)
    button:SetHeight(24)
    button:SetPoint("TOPLEFT", panel, "TOPLEFT", xOffset, yOffset)
    button:SetText(action.label)
    button:RegisterForDrag("LeftButton")

    button:SetScript("OnClick", function(self)
        if self.macroDragTime and GetTime() - self.macroDragTime < 0.75 then
            self.macroDragTime = nil
            return
        end

        self.macroDragTime = nil
        SendServerCommand(action.command, action.label)
    end)
    button:SetScript("OnDragStart", function(self)
        self.macroDragTime = GetTime()
        HandleActionDrag(action)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(action.label, 1, 0.82, 0)
        GameTooltip:AddLine(action.tooltip, 1, 1, 1, true)
        GameTooltip:AddLine("Click: " .. action.command, 0.75, 0.75, 0.75, true)
        GameTooltip:AddLine(
            "Drag: place its addon-managed macro on the cursor.",
            0.45,
            0.8,
            1,
            true
        )
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function CreatePanel()
    panel = CreateFrame("Frame", PANEL_NAME, UIParent)
    panel:SetWidth(370)
    panel:SetHeight(335)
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
    subtitle:SetText("Click an action or drag its macro to an action bar")
    subtitle:SetTextColor(0.75, 0.75, 0.75)

    local closeButton = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -3)
    closeButton:SetScript("OnClick", function()
        SetPanelShown(false)
    end)
    AddTooltip(closeButton, "Hide panel", "Show it again with /cai show or /cai toggle.")

    local buttonLayout = {
        { width = 145, x = 34, y = -60 },
        { width = 145, x = 191, y = -60 },
        { width = 145, x = 34, y = -91 },
        { width = 145, x = 191, y = -91 },
        { width = 96, x = 31, y = -122 },
        { width = 96, x = 137, y = -122 },
        { width = 96, x = 243, y = -122 },
    }

    for index, action in ipairs(ACTIONS) do
        local layout = buttonLayout[index]
        CreateActionButton(action, layout.width, layout.x, layout.y)
    end

    local settingsFrame = CreateFrame("Frame", nil, panel)
    settingsFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -158)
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
    Print("Commands: /cai show, hide, toggle, reset, macros, help")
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
    elseif command == "macros" then
        EnsureAllManagedMacros(true)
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
    if event == "ADDON_LOADED" and loadedAddon == ADDON_NAME then
        InitializeSavedVariables()
        CreatePanel()
        ApplySavedPosition()
        UpdateSettingsDisplay()
        SetPanelShown(db.shown)

        self:RegisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("UPDATE_MACROS")
        self:UnregisterEvent("ADDON_LOADED")
        return
    end

    if event == "PLAYER_LOGIN" then
        EnsureAllManagedMacros(true)
        self:UnregisterEvent("PLAYER_LOGIN")
    elseif event == "PLAYER_REGEN_ENABLED" and macroCombatDeferred then
        EnsureAllManagedMacros(true)
    elseif event == "UPDATE_MACROS" then
        RefreshMacroStatus()
    end
end)
