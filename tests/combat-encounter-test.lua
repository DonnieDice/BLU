-- Boss encounter sounds/music override generic combat starts in either event order.
local callbacks, played, stopped, timers = {}, {}, {}, {}
local inCombat = false
local now = 10
local nextHandle = 100

local function check(condition, message)
    if not condition then error("CHECK FAILED: " .. message, 2) end
end
local function capture(name)
    return function(_, callback)
        callbacks[name] = callback
        return function() callbacks[name] = nil end
    end
end
local Combat = {
    OnEnter = capture("enter"), OnLeave = capture("leave"), OnLowHealth = capture("lowHealth"),
    OnExecuteWindow = capture("execute"), OnTargetLost = capture("targetLost"),
    OnResourceCapped = capture("capped"), OnResourceLow = capture("lowResource"),
    OnCrit = capture("crit"), OnCritHeal = capture("critHeal"),
    OnCritHealReceived = capture("critHealReceived"), OnProc = capture("proc"),
    OnEncounterStart = capture("bossStart"), OnEncounterEnd = capture("bossEnd"),
    OnPvPVictory = capture("pvpVictory"),
    IsInCombat = function() return inCombat end,
}

_G.GetTime = function() return now end
_G.GetCVar = function() return "1" end
_G.SetCVar = function() end
_G.StopSound = function(handle, fade) stopped[#stopped + 1] = { handle = handle, fade = fade } end
_G.StopMusic = function() end
_G.RGXFramework = {
    GetCombat = function() return Combat end,
    GetAuras = function() return { HasPlayerAura = function() return false end } end,
    After = function(_, delay, callback) timers[#timers + 1] = { delay = delay, callback = callback } end,
}

local registry = { sounds = {} }
for _, id in ipairs({ "general_track", "boss_track" }) do
    registry.sounds[id] = { duration = 2 }
end
function registry:GetSound(id) return self.sounds[id] end
function registry:PlaySound(id, _, options)
    nextHandle = nextHandle + 1
    played[#played + 1] = {
        id = id,
        trigger = options and options.triggerIdOverride,
        handle = nextHandle,
    }
    return true, nextHandle, "Music"
end

_G.BLU = {
    db = {
        enabled = true,
        modules = { combat = true },
        combat = {
            selectedSounds = {
                combat_start_sound = "generic_start",
                encounterstart = "boss_start",
                encounterend = "boss_end",
                encountervictory = "boss_victory",
                combat_music_track = "general_track",
                combat_boss_music_track = "boss_track",
            },
            soundVolumes = {},
        },
    },
    Modules = { registry = registry },
    PrintDebug = function() end,
    Emit = function() end,
}

local module = assert(loadfile("modules/Combat/Combat.lua"))("BLU")
module:Init()

local function countTrigger(trigger)
    local count = 0
    for _, call in ipairs(played) do
        if call.trigger == trigger then count = count + 1 end
    end
    return count
end

local function resetScenario()
    inCombat = false
    module:Cleanup()
    played, stopped, timers = {}, {}, {}
    now = now + 2
    module:Init()
end

local function flushCombatStart()
    check(#timers == 1 and timers[1].delay == 0, "combat start has one deferred resolution")
    local callback = timers[1].callback
    timers = {}
    callback()
end

local function enterCombat()
    inCombat = true
    callbacks.enter()
end

-- Encounter arrives after combat start but before its deferred resolution.
resetScenario()
enterCombat()
callbacks.bossStart(1, "Boss", 1, 5)
flushCombatStart()
check(countTrigger("encounterstart") == 1, "boss start plays once")
check(countTrigger("combat_start_sound") == 0, "configured boss start suppresses generic combat start")
check(countTrigger("combat_boss_music_track") == 1, "boss music starts exactly once")
check(countTrigger("combat_music_track") == 0, "general music never overlaps an early boss encounter")

-- Encounter arrives before combat start; the deferred resolution uses boss state.
resetScenario()
callbacks.bossStart(1, "Boss", 1, 5)
enterCombat()
flushCombatStart()
check(countTrigger("encounterstart") == 1, "boss-before-combat still plays boss start once")
check(countTrigger("combat_start_sound") == 0, "boss-before-combat suppresses generic sound")
check(countTrigger("combat_boss_music_track") == 1, "boss-before-combat starts one boss track")
check(countTrigger("combat_music_track") == 0, "boss-before-combat never starts general music")

-- Ordinary combat retains the generic sound and music fallbacks.
resetScenario()
enterCombat()
flushCombatStart()
check(countTrigger("combat_start_sound") == 1, "ordinary combat plays generic start")
check(countTrigger("combat_music_track") == 1, "ordinary combat plays general music")
check(countTrigger("encounterstart") == 0 and countTrigger("combat_boss_music_track") == 0,
    "ordinary combat does not fabricate an encounter")

-- An encounter without boss-specific selections retains generic fallbacks.
resetScenario()
BLU.db.combat.selectedSounds.encounterstart = "None"
BLU.db.combat.selectedSounds.combat_boss_music_track = "None"
enterCombat()
flushCombatStart()
callbacks.bossStart(1, "Boss", 1, 5)
check(countTrigger("combat_start_sound") == 1, "missing boss sound leaves generic start as fallback")
check(countTrigger("combat_music_track") == 1, "missing boss music leaves general track running")
check(countTrigger("encounterstart") == 0 and countTrigger("combat_boss_music_track") == 0,
    "unset boss selections stay silent")

-- Boss sound works independently of boss music.
resetScenario()
BLU.db.combat.selectedSounds.encounterstart = "boss_start"
BLU.db.combat.selectedSounds.combat_boss_music_track = "None"
enterCombat()
callbacks.bossStart(1, "Boss", 1, 5)
flushCombatStart()
check(countTrigger("encounterstart") == 1, "boss start does not depend on a boss music selection")
check(countTrigger("combat_start_sound") == 0, "boss sound still overrides generic start")
check(countTrigger("combat_music_track") == 1, "general music remains the fallback")

-- A late encounter replaces an already-started generic sound and track.
resetScenario()
BLU.db.combat.selectedSounds.combat_boss_music_track = "boss_track"
enterCombat()
flushCombatStart()
local genericSoundHandle, generalMusicHandle
for _, call in ipairs(played) do
    if call.trigger == "combat_start_sound" then genericSoundHandle = call.handle end
    if call.trigger == "combat_music_track" then generalMusicHandle = call.handle end
end
callbacks.bossStart(1, "Boss", 1, 5)
check(countTrigger("encounterstart") == 1 and countTrigger("combat_boss_music_track") == 1,
    "late encounter starts the boss-specific sound and track")
local stoppedGeneric, stoppedGeneral = false, false
for _, call in ipairs(stopped) do
    if call.handle == genericSoundHandle and call.fade == 0 then stoppedGeneric = true end
    if call.handle == generalMusicHandle and call.fade == 0 then stoppedGeneral = true end
end
check(stoppedGeneric and stoppedGeneral, "late boss overrides stop generic sound/music without a fade overlap")

-- End and victory remain distinct; a wipe has no victory callback sound.
resetScenario()
callbacks.bossEnd(1, "Boss", 1, 5, 0)
check(countTrigger("encounterend") == 1 and countTrigger("encountervictory") == 0,
    "a wipe plays encounter end without victory")
resetScenario()
callbacks.bossEnd(1, "Boss", 1, 5, 1)
check(countTrigger("encounterend") == 1 and countTrigger("encountervictory") == 1,
    "a victory keeps the existing end plus victory behavior")

print("COMBAT ENCOUNTER OK (boss/generic precedence, both event orders, fallbacks, no overlap, end/victory)")
