local addonFile = assert(arg[1], "usage: wow_api_smoke.lua <addon.lua>")

local function fail(message)
    error("smoke test failed: " .. message, 0)
end

local function expect(condition, message)
    if not condition then
        fail(message)
    end
end

local function newEnvironment(accountMacros, characterMacros, startsInCombat)
    local state = {
        accountMacros = accountMacros or {},
        characterMacros = characterMacros or {},
        combat = startsInCombat and true or false,
        created = 0,
        frames = {},
        messages = {},
        pickedUpMacro = nil,
        sentCommands = {},
        time = 100,
    }

    MAX_ACCOUNT_MACROS = 36
    MAX_CHARACTER_MACROS = 18
    BlaineCompAInionControlDB = nil
    SlashCmdList = {}
    UISpecialFrames = {}
    UIParent = {}

    DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message)
            table.insert(state.messages, message)
        end,
    }

    GameTooltip = {}
    function GameTooltip:SetOwner() end
    function GameTooltip:SetText() end
    function GameTooltip:AddLine() end
    function GameTooltip:Show() end
    function GameTooltip:Hide() end

    tinsert = table.insert

    local frameMethods = {}

    function frameMethods:SetWidth(value)
        self.width = value
    end

    function frameMethods:SetHeight(value)
        self.height = value
    end

    function frameMethods:SetFrameStrata() end
    function frameMethods:SetMovable() end
    function frameMethods:EnableMouse() end
    function frameMethods:SetClampedToScreen() end
    function frameMethods:SetBackdrop() end
    function frameMethods:SetBackdropColor() end
    function frameMethods:SetBackdropBorderColor() end
    function frameMethods:SetTextColor() end
    function frameMethods:SetJustifyH() end

    function frameMethods:RegisterForDrag()
        self.registeredForDrag = true
    end

    function frameMethods:RegisterEvent(event)
        self.events[event] = true
    end

    function frameMethods:UnregisterEvent(event)
        self.events[event] = nil
    end

    function frameMethods:SetScript(scriptName, handler)
        self.scripts[scriptName] = handler
    end

    function frameMethods:CreateFontString()
        local fontString = {
            scripts = {},
            events = {},
            shown = true,
        }
        setmetatable(fontString, { __index = frameMethods })
        return fontString
    end

    function frameMethods:SetPoint(point, _, relativePoint, x, y)
        self.point = point
        self.relativePoint = relativePoint
        self.x = x
        self.y = y
    end

    function frameMethods:ClearAllPoints()
        self.point = nil
    end

    function frameMethods:GetPoint()
        return self.point or "CENTER", UIParent, self.relativePoint or "CENTER",
            self.x or 0, self.y or 0
    end

    function frameMethods:SetText(text)
        self.text = text
    end

    function frameMethods:Show()
        local wasShown = self.shown
        self.shown = true
        if not wasShown and self.scripts.OnShow then
            self.scripts.OnShow(self)
        end
    end

    function frameMethods:Hide()
        local wasShown = self.shown
        self.shown = false
        if wasShown and self.scripts.OnHide then
            self.scripts.OnHide(self)
        end
    end

    function frameMethods:IsShown()
        return self.shown
    end

    function frameMethods:StartMoving() end
    function frameMethods:StopMovingOrSizing() end

    function CreateFrame(_, name)
        local frame = {
            events = {},
            name = name,
            scripts = {},
            shown = true,
        }
        setmetatable(frame, { __index = frameMethods })
        table.insert(state.frames, frame)
        if name then
            _G[name] = frame
        end
        return frame
    end

    local function getMacro(index)
        if index <= MAX_ACCOUNT_MACROS then
            return state.accountMacros[index]
        end

        return state.characterMacros[index - MAX_ACCOUNT_MACROS]
    end

    function GetNumMacros()
        return #state.accountMacros, #state.characterMacros
    end

    function GetMacroInfo(index)
        local macro = getMacro(index)
        if macro then
            return macro.name, macro.icon, macro.body
        end
    end

    function GetMacroBody(index)
        local macro = getMacro(index)
        return macro and macro.body or nil
    end

    function CreateMacro(name, icon, body, perCharacter)
        expect(not state.combat, "CreateMacro called during combat")
        local macros = state.accountMacros
        local index

        if perCharacter then
            macros = state.characterMacros
            expect(#macros < MAX_CHARACTER_MACROS, "character macro overflow")
            table.insert(macros, { name = name, icon = icon, body = body })
            index = MAX_ACCOUNT_MACROS + #macros
        else
            expect(#macros < MAX_ACCOUNT_MACROS, "account macro overflow")
            table.insert(macros, { name = name, icon = icon, body = body })
            index = #macros
        end

        state.created = state.created + 1
        return index
    end

    function PickupMacro(index)
        state.pickedUpMacro = index
    end

    function SendChatMessage(command, channel)
        table.insert(state.sentCommands, { command = command, channel = channel })
    end

    function InCombatLockdown()
        return state.combat
    end

    function GetTime()
        return state.time
    end

    local chunk = assert(loadfile(addonFile))
    chunk()

    function state:findEventFrame()
        for _, frame in ipairs(self.frames) do
            if frame.events.ADDON_LOADED then
                return frame
            end
        end
        fail("event frame was not created")
    end

    function state:findButton(label)
        for _, frame in ipairs(self.frames) do
            if frame.text == label and frame.registeredForDrag then
                return frame
            end
        end
        fail("button not found: " .. label)
    end

    return state
end

local collision = {
    name = "bCAI:Summon",
    icon = 1,
    body = "/run print(\"unrelated\")",
}
local state = newEnvironment({ collision }, {}, true)
local eventFrame = state:findEventFrame()

eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "BlaineCompAInionControl")
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
expect(state.created == 0, "macros were created during combat")

state.combat = false
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
expect(state.created == 7, "combat-deferred action macros were not created")
expect(#state.accountMacros == 8, "unexpected account macro count")
expect(state.accountMacros[1].body == collision.body, "unrelated name collision was overwritten")

local signedMacros = 0
for _, macro in ipairs(state.accountMacros) do
    if string.find(macro.body, "%-%- bCAI$") then
        signedMacros = signedMacros + 1
    end
end
expect(signedMacros == 7, "not all seven signed macros exist")

eventFrame.scripts.OnEvent(eventFrame, "PLAYER_LOGIN")
expect(state.created == 7, "existing managed macros were not reused")

local attackButton = state:findButton("Attack")
attackButton.scripts.OnClick(attackButton)
expect(
    state.sentCommands[#state.sentCommands].command == ".compainion attack",
    "normal click did not send the audited Attack command"
)

local followButton = state:findButton("Follow")
local sentBeforeDrag = #state.sentCommands
followButton.scripts.OnDragStart(followButton)
expect(state.pickedUpMacro ~= nil, "drag did not place a macro on the cursor")
followButton.scripts.OnClick(followButton)
expect(#state.sentCommands == sentBeforeDrag, "drag also executed the action")

state.combat = true
local pickupBeforeCombatDrag = state.pickedUpMacro
attackButton.scripts.OnDragStart(attackButton)
expect(state.pickedUpMacro == pickupBeforeCombatDrag, "combat drag changed the cursor")
expect(state.created == 7, "combat drag created a macro")

local fullAccount = {}
local fullCharacter = {}
for index = 1, MAX_ACCOUNT_MACROS do
    fullAccount[index] = {
        name = "Global" .. index,
        icon = 1,
        body = "/run print(" .. index .. ")",
    }
end

local fallbackState = newEnvironment(fullAccount, {}, false)
local fallbackEventFrame = fallbackState:findEventFrame()
fallbackEventFrame.scripts.OnEvent(
    fallbackEventFrame,
    "ADDON_LOADED",
    "BlaineCompAInionControl"
)
fallbackEventFrame.scripts.OnEvent(fallbackEventFrame, "PLAYER_LOGIN")
expect(
    #fallbackState.characterMacros == 7,
    "character macro slots were not used when account slots were full"
)
expect(fallbackState.created == 7, "character fallback did not create seven macros")

for index = 1, MAX_CHARACTER_MACROS do
    fullCharacter[index] = {
        name = "Char" .. index,
        icon = 1,
        body = "/run print(" .. index .. ")",
    }
end

local fullState = newEnvironment(fullAccount, fullCharacter, false)
local fullEventFrame = fullState:findEventFrame()
fullEventFrame.scripts.OnEvent(
    fullEventFrame,
    "ADDON_LOADED",
    "BlaineCompAInionControl"
)
fullEventFrame.scripts.OnEvent(fullEventFrame, "PLAYER_LOGIN")
expect(fullState.created == 0, "macro was created despite exhausted slots")

local summonButton = fullState:findButton("Summon")
summonButton.scripts.OnDragStart(summonButton)
expect(fullState.pickedUpMacro == nil, "full-slot drag put an invalid macro on the cursor")

local sawFullWarning = false
for _, message in ipairs(fullState.messages) do
    if string.find(message, "slots are full", 1, true) then
        sawFullWarning = true
    end
end
expect(sawFullWarning, "full macro slots were not reported")

print("WoW API macro-management smoke test: PASS")
