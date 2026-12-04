--=====================================================================================
-- BLU Honor Rank Module
-- Handles Honor rank up sounds
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local HonorRank = {}

local HONOR_EVENT_ID_LEVEL = "honor_level_update"
local HONOR_EVENT_ID_RANK = "honor_pvp_rank_changed"
local HONOR_EVENT_ID_XP = "honor_xp_update"
local HONOR_EVENT_ID_ENTERING_WORLD = "honor_player_entering_world"
local HONOR_SOUND_COOLDOWN_SECONDS = 0.30
local HONOR_CHECK_DELAY_SECONDS = 0.20

HonorRank.currentHonorLevel = nil
HonorRank.lastSoundAt = 0
HonorRank.pendingCheck = false
HonorRank.frameworkSubscriptions = {}

local function GetCurrentHonorLevel()
    local level = 0

    if type(UnitHonorLevel) == "function" then
        local ok, value = pcall(UnitHonorLevel, "player")
        if ok and type(value) == "number" then
            level = value
        end
    elseif type(UnitPVPRank) == "function" then
        local ok, value = pcall(UnitPVPRank, "player")
        if ok and type(value) == "number" then level = value end
    end

    return math.max(0, math.floor(level or 0))
end

function HonorRank:IsEnabled()
    if not BLU.db then return false end
    if not BLU.db.enabled then return false end
    if not BLU.db.enableHonorRank then return false end
    if BLU.db.modules and BLU.db.modules.honorrank == false then return false end
    return true
end

function HonorRank:UpdateCurrentHonorLevel()
    local success, err = pcall(function()
        self.currentHonorLevel = GetCurrentHonorLevel()
    end)
    if not success then
        BLU:PrintError("Error in HonorRank:UpdateCurrentHonorLevel: " .. tostring(err))
    end
end

function HonorRank:EvaluateHonorLevelChange(triggerName)
    if not self:IsEnabled() then
        self:UpdateCurrentHonorLevel()
        return
    end

    local newLevel = GetCurrentHonorLevel()
    local oldLevel = self.currentHonorLevel

    if oldLevel == nil then
        self.currentHonorLevel = newLevel
        return
    end

    if newLevel > oldLevel then
        self:PlayHonorSound()

        if BLU.db and BLU.db.debugMode then
            BLU:Print(BLU:Loc("DEBUG_HONOR_LEVEL_INCREASED", oldLevel, newLevel, tostring(triggerName or "unknown")))
        end
    elseif BLU.db and BLU.db.debugMode and newLevel < oldLevel then
        BLU:Print(BLU:Loc("DEBUG_HONOR_LEVEL_RESYNC", oldLevel, newLevel, tostring(triggerName or "unknown")))
    end

    self.currentHonorLevel = newLevel
end

function HonorRank:QueueHonorLevelCheck(triggerName, delaySeconds)
    if self.pendingCheck then
        return
    end

    self.pendingCheck = true
    local token = self.lifecycleToken
    self.checkTimer = _G.RGXFramework:After(delaySeconds or HONOR_CHECK_DELAY_SECONDS, function()
        if token ~= self.lifecycleToken then return end
        self.checkTimer = nil
        self.pendingCheck = false
        self:EvaluateHonorLevelChange(triggerName)
    end)
end

function HonorRank:SubscribeFrameworkTriggers()
    if #self.frameworkSubscriptions > 0 then return end
    local RGX = _G.RGXFramework
    local function add(unsubscribe)
        if type(unsubscribe) == "function" then
            self.frameworkSubscriptions[#self.frameworkSubscriptions + 1] = unsubscribe
        end
    end
    local Honor = RGX and RGX.GetHonor and RGX:GetHonor()
    if Honor and Honor.OnHonorGain then
        add(Honor:OnHonorGain(function() BLU:PlayCategorySound("honorgain") end))
    end
    local Combat = RGX and RGX.GetCombat and RGX:GetCombat()
    if Combat and Combat.OnPvPVictory then
        add(Combat:OnPvPVictory(function() BLU:PlayCategorySound("pvpvictory") end))
    end
end

function HonorRank:Init()
    if BLU.Catalog and BLU.Catalog.sections then self.lifecycleToken = (self.lifecycleToken or 0) + 1 end
    self.registeredEvents = {}
    local RGX = _G.RGXFramework
    local function Bind(event, id, callback)
        if RGX and RGX.HasEvent and not RGX:HasEvent(event) then return end
        BLU:RegisterEvent(event, callback, id)
        self.registeredEvents[event] = id
    end

    if type(UnitHonorLevel) == "function" then
        Bind("HONOR_LEVEL_UPDATE", HONOR_EVENT_ID_LEVEL, function(event, ...)
            self:OnHonorLevelUpdate(event, ...)
        end)
    end
    Bind("PLAYER_PVP_RANK_CHANGED", HONOR_EVENT_ID_RANK, function(event, ...)
        self:OnPvPRankChanged(event, ...)
    end)
    Bind("HONOR_XP_UPDATE", HONOR_EVENT_ID_XP, function(event, ...)
        self:OnHonorXPUpdate(event, ...)
    end)
    Bind("PLAYER_ENTERING_WORLD", HONOR_EVENT_ID_ENTERING_WORLD, function(event, ...)
        self:OnPlayerEnteringWorld(event, ...)
    end)

    self:SubscribeFrameworkTriggers()
    self:UpdateCurrentHonorLevel()
    BLU:PrintDebug(BLU:Loc("MODULE_LOADED", "HonorRank"))
end

function HonorRank:Cleanup()
    for i = #self.frameworkSubscriptions, 1, -1 do pcall(self.frameworkSubscriptions[i]) end
    self.frameworkSubscriptions = {}
    for event, id in pairs(self.registeredEvents or {}) do BLU:UnregisterEvent(event, id) end
    self.registeredEvents = {}
    if BLU.Catalog and BLU.Catalog.sections then
        self.lifecycleToken = (self.lifecycleToken or 0) + 1
        if self.checkTimer then BLU:CancelTimer(self.checkTimer) end
        self.checkTimer = nil
        self.pendingCheck = false
        self.currentHonorLevel = nil
        self.lastSoundAt = 0
    end
    BLU:PrintDebug(BLU:Loc("MODULE_CLEANED_UP", "HonorRank"))
end

function HonorRank:OnHonorLevelUpdate(event, ...)
    self:QueueHonorLevelCheck(event, 0.05)
end

function HonorRank:OnPvPRankChanged(event, unitTarget)
    if unitTarget ~= nil and unitTarget ~= "player" then return end
    self:QueueHonorLevelCheck(event, HONOR_CHECK_DELAY_SECONDS)
end

function HonorRank:OnHonorXPUpdate(event, ...)
    self:QueueHonorLevelCheck(event, HONOR_CHECK_DELAY_SECONDS)
end

function HonorRank:OnPlayerEnteringWorld(event, ...)
    self:QueueHonorLevelCheck(event, 1.0)
end

function HonorRank:PlayHonorSound()
    local now = GetTime and GetTime() or 0
    if self.lastSoundAt and (now - self.lastSoundAt) < HONOR_SOUND_COOLDOWN_SECONDS then
        return
    end
    self.lastSoundAt = now
    BLU:PlayCategorySound("honorrank")
end

BLU.Modules = BLU.Modules or {}
BLU.Modules["honor"] = HonorRank

return HonorRank
