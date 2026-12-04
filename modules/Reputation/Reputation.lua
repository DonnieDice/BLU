--=====================================================================================
-- BLU Reputation Module
-- Handles reputation gain sounds
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local Reputation = {}

local REPUTATION_EVENT_ID_UPDATE = "reputation_update"
local REPUTATION_EVENT_ID_LOGIN = "reputation_login"
local REPUTATION_SCAN_DELAY_SECONDS = 0.10

-- Reputation rank names
local REPUTATION_RANKS = {
    [1] = "Hated",
    [2] = "Hostile", 
    [3] = "Unfriendly",
    [4] = "Neutral",
    [5] = "Friendly",
    [6] = "Honored",
    [7] = "Revered",
    [8] = "Exalted"
}

Reputation.RANKS = REPUTATION_RANKS

local function GetFactionCount()
    local RGX = _G.RGXFramework
    if RGX and RGX.API and type(RGX.API.GetFactionCount) == "function" then
        return tonumber(RGX.API.GetFactionCount()) or 0
    end
    return 0
end

local function GetFactionData(index)
    local RGX = _G.RGXFramework
    if RGX and RGX.API and type(RGX.API.GetFactionDataByIndex) == "function" then
        return RGX.API.GetFactionDataByIndex(index)
    end
    return nil
end

-- Module initialization
function Reputation:Init()
    if BLU.Catalog and BLU.Catalog.sections then self.lifecycleToken = (self.lifecycleToken or 0) + 1 end
    self.reputationData = {}
    self.pendingScan = false

    BLU:RegisterEvent("UPDATE_FACTION", function(...) self:OnUpdateFaction(...) end, REPUTATION_EVENT_ID_UPDATE)
    BLU:RegisterEvent("PLAYER_ENTERING_WORLD", function(...) self:OnPlayerEnteringWorld(...) end, REPUTATION_EVENT_ID_LOGIN)

    self:ScanReputation()
    BLU:PrintDebug(BLU:Loc("MODULE_LOADED", "Reputation"))
end

-- Cleanup function
function Reputation:Cleanup()
    BLU:UnregisterEvent("UPDATE_FACTION", REPUTATION_EVENT_ID_UPDATE)
    BLU:UnregisterEvent("PLAYER_ENTERING_WORLD", REPUTATION_EVENT_ID_LOGIN)
    self.pendingScan = false
    if BLU.Catalog and BLU.Catalog.sections then
        self.lifecycleToken = (self.lifecycleToken or 0) + 1
        if self.scanTimer then BLU:CancelTimer(self.scanTimer) end
        self.scanTimer = nil
        self.reputationData = {}
    end
    BLU:PrintDebug(BLU:Loc("MODULE_CLEANED_UP", "Reputation"))
end

-- Scan current reputation standings
function Reputation:ScanReputation()
    local numFactions = GetFactionCount()
    for i = 1, numFactions do
        local factionData = GetFactionData(i)
        if factionData and factionData.name and factionData.reaction then
            self.reputationData[factionData.name] = {
                standing = factionData.reaction,
                value = factionData.currentStanding
            }
        end
    end
end

-- Handle faction updates
function Reputation:OnUpdateFaction(event)
    if not BLU.db or not BLU.db.enabled then return end
    if BLU.db.enableReputation == false then return end
    if BLU.db.modules and BLU.db.modules.reputation == false then return end

    if self.pendingScan then
        return
    end

    self.pendingScan = true
    local token = self.lifecycleToken
    self.scanTimer = _G.RGXFramework:After(REPUTATION_SCAN_DELAY_SECONDS, function()
        if token ~= self.lifecycleToken then return end
        self.scanTimer = nil
        self.pendingScan = false
        self:CheckReputationChanges()
    end)
end

function Reputation:OnPlayerEnteringWorld()
    self:ScanReputation()
end

-- Check for reputation standing changes
function Reputation:CheckReputationChanges()
    local playSound = false
    local discovered = false
    local factionGains = {}
    local numFactions = GetFactionCount()

    for i = 1, numFactions do
        local factionData = GetFactionData(i)
        if factionData and factionData.name and factionData.reaction then
            local oldData = self.reputationData[factionData.name]

            if oldData and factionData.factionID
                and (factionData.reaction > oldData.standing
                    or (factionData.currentStanding or 0) > (oldData.value or 0)) then
                factionGains[#factionGains + 1] = factionData.factionID
            end

            if oldData and factionData.reaction > oldData.standing then
                playSound = true
                if BLU.db and BLU.db.debugMode then
                    BLU:Print(BLU:Loc("DEBUG_REPUTATION_INCREASED",
                        factionData.name,
                        REPUTATION_RANKS[oldData.standing] or BLU:Loc("UNKNOWN"),
                        REPUTATION_RANKS[factionData.reaction] or BLU:Loc("UNKNOWN")))
                end
            elseif not oldData and not factionData.isHeader
                and BLU.Catalog and BLU.Catalog.target == "forever" then
                discovered = true
                if BLU.db and BLU.db.debugMode then
                    BLU:Print("New faction discovered: " .. factionData.name)
                end
            end

            self.reputationData[factionData.name] = {
                standing = factionData.reaction,
                value = factionData.currentStanding
            }
        end
    end

    if playSound then self:PlayReputationSound() end
    if discovered then self:PlayFactionDiscoverySound() end
    for _, factionID in ipairs(factionGains) do self:PlayFactionSound(factionID) end
end

-- Play reputation sound
function Reputation:PlayReputationSound()
    BLU:PlayCategorySound("reputation")
end

function Reputation:PlayFactionDiscoverySound()
    BLU:PlayCategorySound("factiondiscovery")
end

function Reputation:PlayFactionSound(factionID)
    if not factionID or not BLU.db then return end
    local triggerId = "reputation_faction_" .. tostring(factionID)
    local selected = BLU.db.selectedSounds and BLU.db.selectedSounds[triggerId]
    if not selected or selected == "None" or selected == "none" then return end
    local volume = (BLU.db.soundVolumes and BLU.db.soundVolumes[triggerId]) or "medium"
    BLU:PlayCategorySound("reputation", selected, {
        volumeSettingOverride = volume,
        triggerIdOverride = triggerId,
    })
end

-- Register module
BLU.Modules = BLU.Modules or {}
BLU.Modules["reputation"] = Reputation

-- Export module
return Reputation
