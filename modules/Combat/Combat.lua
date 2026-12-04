--=====================================================================================
-- BLU Combat Module
-- Drives the combat options panel sound triggers.
-- Sounds are stored per-trigger in BLU.db.combat.selectedSounds[triggerId]
-- and played via the registry (any sound from any loaded pack).
--
-- Panel page 1 triggers:
--   combat_start_sound  -> PLAYER_REGEN_DISABLED
--   combat_end_sound    -> PLAYER_REGEN_ENABLED
--   combat_music_track  -> PLAYER_REGEN_DISABLED  (music channel intent)
--   low_health          -> UNIT_HEALTH player < 35%
--   execute_window      -> UNIT_HEALTH target < 20%
--   encounterstart      -> ENCOUNTER_START (boss-specific start override)
--   encounterend        -> ENCOUNTER_END (victory or wipe)
--   encountervictory    -> ENCOUNTER_END (success == 1)
--
-- Panel page 2 triggers:
--   proc_trigger    -> UNIT_AURA on player (aura gained — generic)
--   lust_sound      -> UNIT_AURA on player, Bloodlust/Heroism/Time Warp/
--                       Ancient Hysteria/Primal Rage specifically gained
--   critical_hit    -> COMBAT_LOG direct/periodic damage + crit, source = player
--   critical_heal   -> COMBAT_LOG direct/periodic heal + crit, source = player
--   resource_capped -> UNIT_POWER_UPDATE/UNIT_POWER_FREQUENT player at 100%
--   resource_low    -> UNIT_POWER_UPDATE/UNIT_POWER_FREQUENT player < 20%
--   target_lost     -> PLAYER_TARGET_CHANGED, no target
--   pvpvictory      -> PVP_MATCH_COMPLETE winner
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local RGX = _G.RGXFramework
local Combat = RGX and RGX:GetCombat()
local Auras = RGX and RGX:GetAuras()
local CombatModule = {}
local InitForeverCombat, CleanupForeverCombat
local function IndependentSections()
    return BLU.Catalog and BLU.Catalog.sections ~= nil
end

local function CancelPending(owner, key)
    local timer = owner[key]
    owner[key] = nil
    if timer and RGX and type(RGX.CancelTimer) == "function" then RGX:CancelTimer(timer) end
end

local PER_TRIGGER_COOLDOWN = 1.0   -- seconds between same trigger fires

-- Spell IDs for the current bloodlust-class raid buffs. Matched by ID
-- (locale-independent) rather than name.
local LUST_SPELL_IDS = {
    [2825]   = true, -- Bloodlust (Shaman)
    [32182]  = true, -- Heroism (Shaman)
    [80353]  = true, -- Time Warp (Mage)
    [90355]  = true, -- Ancient Hysteria (Hunter exotic pet ability)
    [264667] = true, -- Primal Rage (Evoker)
}

CombatModule.lastSoundAt          = {}
CombatModule.hadLust              = false -- edge-detect Bloodlust-class buffs on player
CombatModule.savedAmbienceEnabled = nil
CombatModule.combatMusicHandle    = nil -- handle of the playing combat track, if any
CombatModule.musicKind            = "general" -- "boss" while an encounter is active
CombatModule.subscriptions        = {}
CombatModule.triggerHandles       = {}
CombatModule.inCombat             = false
CombatModule.encounterActive      = false
CombatModule.combatStartToken     = 0
CombatModule.combatStartPending   = false

local function Subscribe(module, unsubscribe)
    if type(unsubscribe) == "function" then
        module.subscriptions[#module.subscriptions + 1] = unsubscribe
    end
end

local function IsEnabled()
    if not BLU.db or BLU.db.enabled == false then return false end
    if BLU.db.modules and BLU.db.modules.combat == false then return false end
    return true
end

local ENCOUNTER_TRIGGERS = { encounterstart = true, encounterend = true, encountervictory = true }
local function CanPlayEncounter()
    if not BLU.db or BLU.db.enabled == false then return false end
    return not (BLU.db.modules and BLU.db.modules.encounter == false)
end

local function CanPlayMusic()
    if not BLU.db or BLU.db.enabled == false then return false end
    return not (BLU.db.modules and BLU.db.modules.music == false)
end

local function CanPlayTrigger(triggerId)
    if ENCOUNTER_TRIGGERS[triggerId] then return CanPlayEncounter() end
    return IsEnabled()
end

local function CanStartTrigger(triggerId)
    local now = GetTime and GetTime() or 0
    local last = CombatModule.lastSoundAt[triggerId] or 0
    if (now - last) < PER_TRIGGER_COOLDOWN then return false end
    CombatModule.lastSoundAt[triggerId] = now
    return true
end

function CombatModule:PlayTrigger(triggerId)
    if not CanPlayTrigger(triggerId) then return false end
    if not CanPlayTrigger(triggerId) then return false end

    local combat = BLU.db and BLU.db.combat
    if not combat then return false end

    local selected = combat.selectedSounds and combat.selectedSounds[triggerId]
    if not selected or selected == "None" or selected == "none" then return false end

    local volume   = (combat.soundVolumes and combat.soundVolumes[triggerId]) or "medium"
    local registry = BLU.Modules and BLU.Modules.registry
    if not (registry and registry.PlaySound) then return false end

    local ok, handle = registry:PlaySound(selected, nil, {
        categoryOverride = "combat",
        volumeSettingOverride = volume,
        triggerIdOverride = triggerId,
    })
    if ok then self.triggerHandles[triggerId] = handle end
    return ok, handle
end

function CombatModule:StopTrigger(triggerId, fadeMs)
    local handle = self.triggerHandles[triggerId]
    self.triggerHandles[triggerId] = nil
    if handle and StopSound then pcall(StopSound, handle, fadeMs or 0) end
end

function CombatModule:MuteAmbientForCombatMusic()
    if type(GetCVar) ~= "function" or type(SetCVar) ~= "function" then
        return
    end

    if self.savedAmbienceEnabled == nil then
        self.savedAmbienceEnabled = GetCVar("Sound_EnableAmbience")
    end

    SetCVar("Sound_EnableAmbience", "0")
end

function CombatModule:RestoreAmbientAfterCombatMusic()
    if self.savedAmbienceEnabled == nil or type(SetCVar) ~= "function" then
        return
    end

    SetCVar("Sound_EnableAmbience", self.savedAmbienceEnabled)
    self.savedAmbienceEnabled = nil
end

-- Combat music is a normal registry sound on the Music channel. The registry hands back a
-- sound handle, which is what lets combat end stop exactly the track combat start began.
-- (The old path called PlayMusic with sound.file, so built-in soundKit tracks never played and
-- volume variants were ignored.)
local COMBAT_MUSIC_FADE_MS = 1000

-- A track is a finite file, so a long fight outlasts it. While still in combat the
-- track is started again when it ends; StopCombatMusic bumps this token so a pending
-- restart from an earlier fight can never fire.
local function IsStillInCombat()
    if Combat and Combat.IsInCombat then
        return Combat:IsInCombat() == true
    end
    return type(UnitAffectingCombat) == "function" and UnitAffectingCombat("player") == true
end

local MUSIC_RESTART_GRACE_SECONDS = 0.05
-- Only music-length tracks are restarted. Most registered sounds carry a 2 second placeholder
-- duration, which must never turn a short sound (or a track of unknown length) into a retrigger loop.
local MUSIC_RESTART_MIN_SECONDS = 20

function CombatModule:StopCombatMusic(fadeMs)
    self.musicToken = (self.musicToken or 0) + 1
    if IndependentSections() then CancelPending(self, "restartTimer") end
    local handle = self.combatMusicHandle
    self.combatMusicHandle = nil
    if handle and StopSound then
        pcall(StopSound, handle, fadeMs == nil and COMBAT_MUSIC_FADE_MS or fadeMs)
    end
    self:RestoreAmbientAfterCombatMusic()
end

-- `isRestart` is the same fight's track starting over. A restart must be seamless: the ambience
-- stays muted (toggling Sound_EnableAmbience off and on again around every restart makes the
-- sound engine hitch) and the zone music is not stopped a second time.
local MUSIC_TRACK_IDS = { general = "combat_music_track", boss = "combat_boss_music_track" }

local function GetCombatSelection(triggerId)
    local combat = BLU.db and BLU.db.combat
    if not combat or not combat.selectedSounds then return nil end
    local selected = combat.selectedSounds[triggerId]
    if not selected or selected == "None" or selected == "none" then return nil end
    return selected
end

local function GetMusicSelection(kind)
    return GetCombatSelection(MUSIC_TRACK_IDS[kind] or MUSIC_TRACK_IDS.general)
end

function CombatModule:PlayCombatMusic(isRestart)
    if not CanPlayMusic() then
        self:StopCombatMusic(0)
        return
    end

    local combat = BLU.db and BLU.db.combat
    if not combat then
        self:StopCombatMusic(0)
        return
    end

    -- A previous track must never stack with the new one.
    if isRestart then
        self.musicToken = (self.musicToken or 0) + 1
        -- The finished track is left to end on its own: stopping it here cut its last moments
        -- off, because the restart fires a hair before the audio actually ends.
        self.combatMusicHandle = nil
    else
        -- Replacing general/boss music must not layer two tracks during a fade.
        self:StopCombatMusic(0)
    end

    local kind = self.musicKind or "general"
    local selected = GetMusicSelection(kind)
    if not selected then return end

    local registry = BLU.Modules and BLU.Modules.registry
    if not (registry and registry.PlaySound) then return end

    local trackId = MUSIC_TRACK_IDS[kind] or MUSIC_TRACK_IDS.general
    local volume = (combat.soundVolumes and combat.soundVolumes[trackId]) or "medium"

    if not isRestart then self:MuteAmbientForCombatMusic() end
    local ok, handle = registry:PlaySound(selected, nil, {
        categoryOverride = "combat",
        volumeSettingOverride = volume,
        triggerIdOverride = trackId,
        stopMusic = not isRestart, -- replace the zone music while the combat track plays
    })
    if ok then
        self.combatMusicHandle = handle
        self:ScheduleCombatMusicRestart(registry, selected)
    else
        self:RestoreAmbientAfterCombatMusic()
    end
end

-- Restart the track when it finishes, but only for the same fight and only while the
-- player is still in combat.
function CombatModule:ScheduleCombatMusicRestart(registry, soundId)
    local info = registry.GetSound and registry:GetSound(soundId)
    local duration = info and tonumber(info.duration)
    if not duration or duration < MUSIC_RESTART_MIN_SECONDS then return end
    local after = RGX and RGX.After
    if type(after) ~= "function" then return end

    local token = self.musicToken
    self.restartTimer = after(RGX, duration + MUSIC_RESTART_GRACE_SECONDS, function()
        if self.musicToken ~= token or not self.combatMusicHandle then return end
        self.restartTimer = nil
        if not IsStillInCombat() then
            self:StopCombatMusic()
            return
        end
        self:PlayCombatMusic(true)
    end)
end

-- RGXAuras owns the 12.1 secret-value boundary and only returns accessible data.
local function PlayerHasLustAura()
    if not Auras then return false end
    for spellId in pairs(LUST_SPELL_IDS) do
        if Auras:HasPlayerAura(spellId) then return true end
    end
    return false
end

function CombatModule:RefreshLustState()
    local hasLust = PlayerHasLustAura()
    if hasLust and not self.hadLust then
        self:PlayTrigger("lust_sound")
    end
    self.hadLust = hasLust
end

-- ── Lifecycle ────────────────────────────────────────────────────────────────

function CombatModule:Init()
    if IndependentSections() then return InitForeverCombat(self) end
    if not Combat then return end
    if #self.subscriptions > 0 then return end
    self.hadLust = PlayerHasLustAura()

    Subscribe(self, Combat:OnEnter(function()
        self.inCombat = true
        self.combatStartToken = self.combatStartToken + 1
        local token = self.combatStartToken
        self.combatStartPending = true
        local function ResolveCombatStart()
            if token ~= self.combatStartToken or not self.inCombat then return end
            self.combatStartPending = false
            -- ENCOUNTER_START and PLAYER_REGEN_DISABLED can arrive together.
            -- Resolve on the next framework timer tick so a configured boss
            -- sound/track wins without playing the generic fallback first.
            if not (self.encounterActive and GetCombatSelection("encounterstart")) then
                self:PlayTrigger("combat_start_sound")
            end
            self:PlayCombatMusic()
        end
        if type(Combat.OnEncounterStart) == "function" and RGX and type(RGX.After) == "function" then
            RGX:After(0, ResolveCombatStart)
        else
            ResolveCombatStart()
        end
    end))

    Subscribe(self, Combat:OnLeave(function()
        self.inCombat = false
        self.combatStartPending = false
        self.combatStartToken = self.combatStartToken + 1
        self.encounterActive = false
        self.musicKind = "general"
        self:StopCombatMusic()
        self:PlayTrigger("combat_end_sound")
    end))

    Subscribe(self, Combat:OnLowHealth(function()
        self:PlayTrigger("low_health")
    end))

    Subscribe(self, Combat:OnExecuteWindow(function()
        self:PlayTrigger("execute_window")
    end))

    Subscribe(self, Combat:OnTargetLost(function()
        self:PlayTrigger("target_lost")
    end))

    Subscribe(self, Combat:OnResourceCapped(function()
        self:PlayTrigger("resource_capped")
    end))

    Subscribe(self, Combat:OnResourceLow(function()
        self:PlayTrigger("resource_low")
    end))

    Subscribe(self, Combat:OnCrit(function(amount, spellName, isMelee)
        self:PlayTrigger("critical_hit")
    end))

    Subscribe(self, Combat:OnCritHeal(function(amount, spellName)
        self:PlayTrigger("critical_heal")
    end))

    if type(Combat.OnCritHealReceived) == "function" then
        Subscribe(self, Combat:OnCritHealReceived(function()
            self:PlayTrigger("critical_heal_received")
        end))
    end

    if type(Combat.OnBloodlust) == "function" then
        Subscribe(self, Combat:OnBloodlust(function()
            self:PlayTrigger("lust_sound")
        end))
        Subscribe(self, Combat:OnProc(function()
            self:PlayTrigger("proc_trigger")
        end))
    else
        Subscribe(self, Combat:OnProc(function()
            self:PlayTrigger("proc_trigger")
            self:RefreshLustState()
        end))
    end

    if type(Combat.OnPowerInfusion) == "function" then
        Subscribe(self, Combat:OnPowerInfusion(function()
            self:PlayTrigger("power_infusion")
        end))
    end

    if type(Combat.OnInterrupt) == "function" then
        Subscribe(self, Combat:OnInterrupt(function()
            self:PlayTrigger("interrupt")
        end))
    end

    if type(Combat.OnEncounterStart) == "function" then
        Subscribe(self, Combat:OnEncounterStart(function()
            self.encounterActive = true
            if GetCombatSelection("encounterstart") then
                -- Also covers an encounter event that arrives after the generic
                -- fallback began: the boss-specific sound replaces it.
                self:StopTrigger("combat_start_sound", 0)
                self:PlayTrigger("encounterstart")
            end
            local previousMusicKind = self.musicKind
            local bossMusic = GetMusicSelection("boss")
            self.musicKind = bossMusic and "boss" or "general"
            if self.inCombat and not self.combatStartPending and (bossMusic or previousMusicKind == "boss") then
                self:PlayCombatMusic()
            end
        end))
    end

    Subscribe(self, Combat:OnEncounterEnd(function(encounterID, encounterName, difficultyID, groupSize, success)
        self.encounterActive = false
        self:PlayTrigger("encounterend")
        if success == 1 then
            self:PlayTrigger("encountervictory")
        end
        if self.musicKind == "boss" then
            self.musicKind = "general"
            if IsStillInCombat() then self:PlayCombatMusic() else self:StopCombatMusic() end
        end
    end))

    Subscribe(self, Combat:OnPvPVictory(function()
        self:PlayTrigger("pvpvictory")
    end))

    BLU:PrintDebug("[Combat] Combat module initialized")
    if BLU.Emit then BLU:Emit("blu:moduleReady", "combat") end
end

function CombatModule:Cleanup()
    if IndependentSections() then return CleanupForeverCombat(self) end
    self.inCombat = false
    self.combatStartPending = false
    self.encounterActive = false
    self.combatStartToken = self.combatStartToken + 1
    self.musicKind = "general"
    self:StopCombatMusic()
    for i = #self.subscriptions, 1, -1 do
        pcall(self.subscriptions[i])
    end
    self.subscriptions = {}
    self.lastSoundAt = {}
    self.triggerHandles = {}
    self.hadLust = false
    BLU:PrintDebug("[Combat] Combat module cleaned up")
end

-- Forever owns three lifecycle controllers. They may share sound helpers and
-- encounter precedence, but never subscription lists or pending music timers.
local function ReleaseSubscriptions(owner)
    for i = #owner.subscriptions, 1, -1 do owner.subscriptions[i]() end
    owner.subscriptions = {}
end

local function ClearTriggerState(sectionKey)
    for triggerId, section in pairs(BLU.Catalog.categoryModules) do
        if section == sectionKey then
            CombatModule:StopTrigger(triggerId, 0)
            CombatModule.lastSoundAt[triggerId] = nil
        end
    end
end

InitForeverCombat = function(self)
    if not Combat then return false end
    if #self.subscriptions > 0 then return true end
    self.inCombat = IsStillInCombat()
    self.hadLust = type(Combat.OnBloodlust) ~= "function" and PlayerHasLustAura() or false
    Subscribe(self, Combat:OnEnter(function()
        self.inCombat = true
        self.combatStartToken = self.combatStartToken + 1
        local token = self.combatStartToken
        CancelPending(self, "startTimer")
        self.combatStartPending = true
        local function resolve()
            if token ~= self.combatStartToken or not self.inCombat then return end
            self.startTimer = nil
            self.combatStartPending = false
            if not (CanPlayEncounter() and self.encounterActive and GetCombatSelection("encounterstart")) then
                self:PlayTrigger("combat_start_sound")
            end
        end
        if type(Combat.OnEncounterStart) == "function" and RGX and type(RGX.After) == "function" then
            self.startTimer = RGX:After(0, resolve)
        else
            resolve()
        end
    end))
    Subscribe(self, Combat:OnLeave(function()
        self.inCombat = false
        self.combatStartPending = false
        self.combatStartToken = self.combatStartToken + 1
        CancelPending(self, "startTimer")
        self:PlayTrigger("combat_end_sound")
    end))
    local triggers = {
        OnLowHealth = "low_health", OnExecuteWindow = "execute_window",
        OnTargetLost = "target_lost", OnResourceCapped = "resource_capped",
        OnResourceLow = "resource_low", OnCrit = "critical_hit",
        OnCritHeal = "critical_heal", OnCritHealReceived = "critical_heal_received",
        OnBloodlust = "lust_sound", OnPowerInfusion = "power_infusion", OnInterrupt = "interrupt",
    }
    for method, trigger in pairs(triggers) do
        if type(Combat[method]) == "function" then
            Subscribe(self, Combat[method](Combat, function() self:PlayTrigger(trigger) end))
        end
    end
    Subscribe(self, Combat:OnProc(function()
        self:PlayTrigger("proc_trigger")
        if type(Combat.OnBloodlust) ~= "function" then self:RefreshLustState() end
    end))
    if BLU.Emit then BLU:Emit("blu:moduleReady", "combat") end
    return true
end

CleanupForeverCombat = function(self)
    self.inCombat = false
    self.combatStartPending = false
    self.combatStartToken = self.combatStartToken + 1
    CancelPending(self, "startTimer")
    ReleaseSubscriptions(self)
    ClearTriggerState("combat")
    self.hadLust = false
end

local Encounters = { subscriptions = {} }
function Encounters:Init()
    if not Combat then return false end
    if #self.subscriptions > 0 then return true end
    if type(Combat.OnEncounterStart) == "function" then
        Subscribe(self, Combat:OnEncounterStart(function()
            CombatModule.encounterActive = true
            if GetCombatSelection("encounterstart") then
                CombatModule:StopTrigger("combat_start_sound", 0)
                CombatModule:PlayTrigger("encounterstart")
            end
        end))
    end
    Subscribe(self, Combat:OnEncounterEnd(function(_, _, _, _, success)
        CombatModule.encounterActive = false
        CombatModule:PlayTrigger("encounterend")
        if success == 1 then CombatModule:PlayTrigger("encountervictory") end
    end))
    return true
end
function Encounters:Cleanup()
    ReleaseSubscriptions(self)
    CombatModule.encounterActive = false
    ClearTriggerState("encounter")
end

local Music = { subscriptions = {}, musicKind = "general", combatStartToken = 0 }
for _, method in ipairs({ "PlayCombatMusic", "StopCombatMusic", "MuteAmbientForCombatMusic",
    "RestoreAmbientAfterCombatMusic", "ScheduleCombatMusicRestart" }) do
    Music[method] = CombatModule[method]
end
function Music:Init()
    if not Combat then return false end
    if #self.subscriptions > 0 then return true end
    self.inCombat = IsStillInCombat()
    local function enter()
        self.inCombat = true
        self.combatStartToken = self.combatStartToken + 1
        local token = self.combatStartToken
        CancelPending(self, "startTimer")
        self.combatStartPending = true
        local function resolve()
            if token ~= self.combatStartToken or not self.inCombat then return end
            self.startTimer = nil
            self.combatStartPending = false
            self:PlayCombatMusic()
        end
        if type(Combat.OnEncounterStart) == "function" and RGX and type(RGX.After) == "function" then
            self.startTimer = RGX:After(0, resolve)
        else
            resolve()
        end
    end
    Subscribe(self, Combat:OnEnter(enter))
    Subscribe(self, Combat:OnLeave(function()
        self.inCombat = false
        self.combatStartPending = false
        self.combatStartToken = self.combatStartToken + 1
        CancelPending(self, "startTimer")
        self.musicKind = "general"
        self:StopCombatMusic()
    end))
    if type(Combat.OnEncounterStart) == "function" then
        Subscribe(self, Combat:OnEncounterStart(function()
            local previous = self.musicKind
            local boss = GetMusicSelection("boss")
            self.musicKind = boss and "boss" or "general"
            if self.inCombat and not self.combatStartPending and (boss or previous == "boss") then
                self:PlayCombatMusic()
            end
        end))
    end
    Subscribe(self, Combat:OnEncounterEnd(function()
        if self.musicKind == "boss" then
            self.musicKind = "general"
            if IsStillInCombat() then self:PlayCombatMusic() else self:StopCombatMusic() end
        end
    end))
    if self.inCombat then enter() end
    return true
end
function Music:Cleanup()
    self.inCombat = false
    self.combatStartPending = false
    self.combatStartToken = self.combatStartToken + 1
    CancelPending(self, "startTimer")
    self:StopCombatMusic(0)
    ReleaseSubscriptions(self)
    self.musicKind = "general"
end

BLU.Modules = BLU.Modules or {}
BLU.Modules["combat"] = CombatModule
if IndependentSections() then
    BLU.Modules["encounter"] = Encounters
    BLU.Modules["music"] = Music
end

return CombatModule
