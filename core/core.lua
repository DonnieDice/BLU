--=====================================================================================
-- BLU Framework
-- Powered by RGX-Framework v2.0
--=====================================================================================

local addonName, addonTable = ...
local RGX = _G.RGXFramework
local ADDON_PATH = "Interface\\AddOns\\" .. addonName .. "\\"
local CORE_EVENT_ID_LOGOUT = "core_player_logout"
local CHAT_ICON = "|T" .. ADDON_PATH .. "media\\Textures\\icon.tga:16:16:0:0|t"
local CHAT_PREFIX = CHAT_ICON .. " - |cffffffff[|r|cff05dffaBLU|r|cffffffff]|r"
local CHAT_DEBUG_PREFIX = CHAT_PREFIX .. " |cffffffff[|r|cff808080DEBUG|r|cffffffff]|r"
local CHAT_ERROR_PREFIX = CHAT_PREFIX .. " |cffffffff[|r|cffff0000ERROR|r|cffffffff]|r"

local function GetAddOnMetadataSafe(self, addonName, key)
    if type(self) == "string" and key == nil then
        key = addonName
        addonName = self
    end
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, value = pcall(C_AddOns.GetAddOnMetadata, addonName, key)
        return ok and value or nil
    elseif GetAddOnMetadata then
        local ok, value = pcall(GetAddOnMetadata, addonName, key)
        return ok and value or nil
    end
    return nil
end

-- ── Bootstrap via RGX-Framework ──────────────────────────────────────────────

if RGX and type(RGX.Addon) == "function" then
    local ok, addonOrErr = pcall(RGX.Addon, addonName, {
        db      = {},
        dbName  = "BLUDB",
        slash   = "blu",
        -- core/interface/minimap.lua owns the single profile-bound button.
        minimap = false,
        brand   = "05dffa",
        onInit  = function(self)
            self:ShowWelcomeMessage()
        end,
    })
    if ok then
        BLU = addonOrErr
    else
        print("BLU: RGX.Addon bootstrap failed: " .. tostring(addonOrErr))
    end
end

-- Fallback constructor if RGX-Framework is absent
if not BLU then
    BLU = {
        name = addonName,
        version = "v9.0.1",
        Modules = {},
        LoadedModules = {},
        events = {},
        debugMode = false,
        isInitialized = false,
    }
end

_G.BLU = BLU

-- Shared tables (compat for modules that access these directly)
BLU.Modules = BLU.Modules or {}
BLU.LoadedModules = BLU.LoadedModules or {}
BLU.hooks = BLU.hooks or {}

-- Shared feature-module toggle maps. The loader and the initialization manager
-- both need the same alias and legacy-toggle resolution; keep one definition.
BLU.ModuleSettingKeys = {
    honor = "honorrank",
    renown = "renownrank",
    delve = "delvecompanion",
    housing = "housing",
}

BLU.ModuleLegacyToggles = {
    levelup = "enableLevelUp",
    achievement = "enableAchievement",
    reputation = "enableReputation",
    quest = "enableQuest",
    battlepet = "enableBattlePet",
    honor = "enableHonorRank",
    renown = "enableRenownRank",
    tradingpost = "enableTradingPost",
    delve = "enableDelveCompanion",
    housing = "enableHousing",
}
BLU.timers = BLU.timers or {}
BLU.debugMode = BLU.debugMode or false
BLU.isInitialized = BLU.isInitialized or false
BLU.GetMetadata = BLU.GetMetadata or GetAddOnMetadataSafe
BLU.name = BLU.name or addonName

-- Several callers still start their text with their own "|cff00ccffBLU:|r" tag. The chat prefix
-- already says BLU, so drop an embedded leading tag instead of printing "[BLU] BLU: ...".
local function StripEmbeddedPrefix(message)
    message = tostring(message)
    return (message:gsub("^|c%x%x%x%x%x%x%x%xBLU:|r%s*", ""):gsub("^BLU:%s*", ""))
end
BLU.StripEmbeddedPrefix = StripEmbeddedPrefix

-- Chat output must follow a window the player can actually see. A client with more than
-- one chat window can leave the default frame hidden (DEFAULT_CHAT_FRAME still points at
-- ChatFrame1), and then every BLU message, Debug Mode output included, is swallowed in
-- silence. Prefer the default when it is shown, otherwise the first shown frame, and fall
-- back to print() only when the client has no chat frame at all.
local function ResolveChatFrame()
    local windowCount = type(NUM_CHAT_WINDOWS) == "number" and NUM_CHAT_WINDOWS or 10
    local first
    for index = 1, windowCount do
        local frame = _G["ChatFrame" .. index]
        if type(frame) == "table" and type(frame.AddMessage) == "function" then
            first = first or frame
            if type(frame.IsShown) ~= "function" or frame:IsShown() then
                return frame
            end
        end
    end
    if type(DEFAULT_CHAT_FRAME) == "table" and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        return DEFAULT_CHAT_FRAME
    end
    return first
end

local function EmitChat(text)
    local frame = ResolveChatFrame()
    if frame then
        frame:AddMessage(text)
        return
    end
    print(text)
end

-- Print message
function BLU:Print(message)
    EmitChat(CHAT_PREFIX .. " " .. StripEmbeddedPrefix(message))
end

-- Print debug message
function BLU:PrintDebug(message)
    if not self.debugMode then
        return
    end

    if not self:IsDebugScopeEnabledForMessage(message) then
        return
    end

    EmitChat(CHAT_DEBUG_PREFIX .. " " .. message)
end

function BLU:Trace(scope, message)
    if not self.debugMode then
        return
    end

    if not self:IsDebugScopeEnabled(scope) then
        return
    end

    self:PrintDebug("[" .. tostring(scope) .. "] " .. tostring(message))
end

-- Print error message
function BLU:PrintError(message)
    EmitChat(CHAT_ERROR_PREFIX .. " " .. StripEmbeddedPrefix(message))
end

function BLU:NormalizeDebugScope(scope)
    if type(scope) ~= "string" or scope == "" then
        return "core"
    end

    local normalized = string.lower(scope)
    normalized = normalized:gsub("^%s+", ""):gsub("%s+$", "")

    if normalized:find("^tabs") then
        return "tabs"
    end
    if normalized:find("^options") then
        return "options"
    end
    if normalized:find("^registry") or normalized:find("^soundregistry") then
        return "registry"
    end
    if normalized:find("^soundpanel") or normalized:find("^sounds") or normalized:find("^usersounds") or normalized:find("^sharedmedia") or normalized:find("^internalsounds") then
        return "sounds"
    end
    if normalized:find("^loader") or normalized:find("^init") then
        return "loader"
    end
    if normalized:find("^database") or normalized:find("^config") then
        return "database"
    end
    if normalized:find("^profiles") then
        return "profiles"
    end
    if normalized:find("^modules") or normalized:find("^module") then
        return "modules"
    end
    if normalized:find("^events") or normalized:find("^combat") or normalized:find("^timer") or normalized:find("^hooks") or normalized:find("^slash") or normalized:find("^welcome") or normalized:find("^state") then
        return "events"
    end
    if normalized:find("^achievement") or normalized:find("^levelup") or normalized:find("^quest") or normalized:find("^reputation") or normalized:find("^battlepet") or normalized:find("^honor") or normalized:find("^renown") or normalized:find("^delve") or normalized:find("^housing") or normalized:find("^tradingpost") then
        return "features"
    end

    return "core"
end

function BLU:IsDebugScopeEnabled(scope)
    local profile = self.db
    if not profile then
        return true
    end

    local scopes = profile.debugScopes
    if type(scopes) ~= "table" then
        return true
    end

    local normalized = self:NormalizeDebugScope(scope)
    if scopes[normalized] == nil then
        return true
    end

    return scopes[normalized] ~= false
end

function BLU:IsDebugScopeEnabledForMessage(message)
    if type(message) ~= "string" then
        return self:IsDebugScopeEnabled("core")
    end

    local rawScope = string.match(message, "^%[([^%]]+)%]")
    if rawScope then
        return self:IsDebugScopeEnabled(rawScope)
    end

    return self:IsDebugScopeEnabled("core")
end

-- RGX-Framework is a required dependency and owns event dispatch. BLU must not
-- build a parallel event frame: that bypasses the framework's protected-dispatch
-- queueing, failure isolation and diagnostics.
local RGX = _G.RGXFramework
if type(RGX) ~= "table" or type(RGX.RegisterEvent) ~= "function" then
    error("BLU requires RGX-Framework to load before core.lua (see RequiredDeps)")
end

function BLU:RegisterEvent(event, callback, id)
    return RGX:RegisterEvent(event, callback, id or "core", self)
end

-- Print debug message (early definition)




-- Framework loaded - BLU is now globally accessible



-- Unregister event
function BLU:UnregisterEvent(event, id)
    return RGX:UnregisterEvent(event, id or "core")
end

--=====================================================================================
-- Timer System — delegates to RGX
--=====================================================================================

function BLU:After(delay, callback)
    local RGX = _G.RGXFramework
    if RGX then return RGX:After(delay, callback) end
    return self:CreateTimer(delay, callback, false)
end

function BLU:CancelTimer(timer)
    local RGX = _G.RGXFramework
    if RGX then RGX:CancelTimer(timer); return end
    if timer then timer.active = false end
end

--=====================================================================================
-- Hook System — delegates to RGX (zero BLU callers, kept as compat shim)
--=====================================================================================

function BLU:Hook(target, method, callback)
    local RGX = _G.RGXFramework
    if RGX and RGX.Hook then return RGX:Hook(target, method, callback) end
end

function BLU:Unhook(target, method)
    local RGX = _G.RGXFramework
    if RGX and RGX.Unhook then return RGX:Unhook(target, method) end
end

--=====================================================================================
-- Slash Commands — delegates to RGX (commands.lua uses raw SLASH_ vars directly)
--=====================================================================================

function BLU:RegisterSlashCommand(command, callback)
    local RGX = _G.RGXFramework
    if RGX then return RGX:RegisterSlashCommand(command, callback) end
end

-- Show welcome message
function BLU:ShowWelcomeMessage()
    if self._welcomeMessageShown then
        self:Trace("Welcome", "Skipped duplicate welcome message")
        return
    end

    if not (self.db and self.db.showWelcomeMessage ~= false) then
        self:Trace("Welcome", "Skipped welcome message")
        return
    end

    local version = self.GetMetadata(addonName, "Version") or self.version or "Unknown"
    print(CHAT_PREFIX .. " Welcome. Use |cff05dffa/blu|r to open the options panel or |cff05dffa/blu help|r for more commands.")
    print(CHAT_PREFIX .. " |cffffff00Version:|r |cff8080ff" .. version .. "|r")
    self._welcomeMessageShown = true
    self:Trace("Welcome", "Displayed welcome message for version " .. tostring(version))
end

--=====================================================================================
-- Module System
--=====================================================================================

-- Register module
function BLU:RegisterModule(module, name, description)
    -- Handle both calling conventions
    if type(module) == "string" then
        -- Old style: (name, module)
        local temp = module
        module = name
        name = temp
    end
    
    self.Modules[name] = module
    if not (self.Catalog and self.Catalog.sections) then
        self.LoadedModules[name] = module
    end
    
    -- Don't auto-init modules here, they're initialized in init.lua
    
    self:PrintDebug("Module registered: " .. name .. (description and (" - " .. description) or ""))
end

-- Get module
function BLU:GetModule(name)
    self:Trace("Modules", "GetModule called for '" .. tostring(name) .. "'")
    return self.Modules[name]
end

--=====================================================================================
-- Advanced Settings Functions
--=====================================================================================

-- Clear sound cache
function BLU:ClearSoundCache()
    self:Trace("Advanced", "ClearSoundCache called")
    if self.Modules.registry and self.Modules.registry.soundCache then
        self.Modules.registry.soundCache = {}
        self:Print("Sound cache cleared")
    end
end

-- Reload modules function
function BLU:ReloadModules()
    self:Trace("Modules", "ReloadModules called")
    if self.Catalog and self.Catalog.sections then return self:ReconcileSections(true) end
    if self.Modules.loader and self.Modules.loader.LoadModulesFromSettings then
        self.Modules.loader:LoadModulesFromSettings()
    end
end

function BLU:Enable()
    self:Trace("State", "Enable called")
    if self.Catalog and self.Catalog.sections then
        if self.db then self.db.enabled = true end
        return self:ReconcileSections()
    end
    -- Already enabled
end

function BLU:Disable()
    self:Trace("State", "Disable called")
    if self.Catalog and self.Catalog.sections and self.db then self.db.enabled = false end
    self:OnDisable()
end

function BLU:OnDisable()
    self:Trace("State", "OnDisable called")
    if self.Catalog and self.Catalog.sections then return self:ReconcileSections(false, true) end
    for name, module in pairs(self.LoadedModules) do
        if module and module.OnDisable then
            module:OnDisable()
        end
    end
end

BLU:RegisterEvent("PLAYER_LOGOUT", function(event)
    BLU:OnDisable()
end, CORE_EVENT_ID_LOGOUT)

-- Copy all BLU functions to addon table so other files can access them via local addonName, addonTable = ...
