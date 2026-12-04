-- Real BLU core, catalog, database, loader, feature chunks and login manager.
-- Fake client events/subscribers measure ownership, not in-game CPU or taint.
local function frameworkSource()
    local function usable(path)
        local file = io.open(path .. "/core/systems/database.lua", "rb")
        if file then file:close() return true end
        return false
    end
    local candidates = { os.getenv("RGXFW_PATH") or "", "../RGX-Framework", "../fw-approved-test" }
    for _, path in ipairs(candidates) do
        if path ~= "" and usable(path) then return path end
    end
    error("no framework source: set RGXFW_PATH to a RGX-Framework checkout")
end
local framework = frameworkSource()
local failures, passed = {}, 0
local function check(value, message) assert(value, message) end
local function count(values)
    local n = 0
    for _ in pairs(values or {}) do n = n + 1 end
    return n
end
local function scenario(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failures[#failures + 1] = name .. ": " .. tostring(err) end
end
local function boot(off, disabled)
    _G.BLU, _G.BLUForeverDB = nil, nil
    local profile = {
        enabled = not disabled, modules = {}, selectedSounds = {}, soundVolumes = {},
        bluCollectionsMigration = 1, bluCombatPagesMigration = 1,
    }
    for key, value in pairs(off or {}) do profile.modules[key] = value end
    _G.BLUDB = { activeProfile = "Default", profiles = { Default = profile } }
    local events, subscriptions, timers, played, stopped = {}, {}, {}, {}, {}
    local clock, inCombat = 100, false
    local cvars = { Sound_EnableAmbience = "1" }
    local reads = { factions = 0, quests = 0, auras = 0 }
    local RGX = { _databases = {}, API = {} }
    _G.RGXFramework = RGX
    function RGX:Print() end
    function RGX:Debug() end
    function RGX:Error(message) error(message) end
    function RGX:GetModule() end
    function RGX:HasEvent() return true end
    function RGX:HasCapability() return true end
    function RGX:RegisterEvent(event, fn, id)
        check(id ~= nil, "all BLU event registrations have stable IDs")
        events[event] = events[event] or {}
        events[event][id] = fn
    end
    function RGX:UnregisterEvent(event, id)
        if events[event] then events[event][id] = nil end
    end
    function RGX:After(delay, fn)
        local timer = { delay = delay, fn = fn }
        timers[timer] = true
        return timer
    end
    function RGX:CancelTimer(timer) timers[timer] = nil end
    function RGX:DeepCopy(value)
        if type(value) ~= "table" then return value end
        local copy = {}
        for key, child in pairs(value) do copy[key] = self:DeepCopy(child) end
        return copy
    end
    function RGX:MergeTable(target, defaults)
        for key, value in pairs(defaults) do if target[key] == nil then target[key] = value end end
    end
    local function watcher(name)
        local w = {}
        setmetatable(w, { __index = function(self, key)
            if key:find("^On") then
                local topic = name .. "." .. key
                local fn = function(_, callback)
                    subscriptions[topic] = subscriptions[topic] or {}
                    subscriptions[topic][callback] = true
                    return function() subscriptions[topic][callback] = nil end
                end
                self[key] = fn
                return fn
            end
        end })
        return w
    end
    local combat, loot, profession, honor = watcher("combat"), watcher("loot"), watcher("profession"), watcher("honor")
    function combat:IsInCombat() return inCombat end
    function RGX:GetCombat() return combat end
    function RGX:GetLoot() return loot end
    function RGX:GetProfession() return profession end
    function RGX:GetHonor() return honor end
    function RGX:GetAuras()
        return { HasPlayerAura = function() reads.auras = reads.auras + 1 return false end }
    end
    RGX.API.GetFactionCount = function() reads.factions = reads.factions + 1 return 0 end
    _G.GetTime = function() return clock end
    _G.UnitName = function() return "Tester" end
    _G.GetRealmName = function() return "Realm" end
    _G.UnitGUID = function() return "Player-Test" end
    _G.UnitPVPRank = function() return 1 end
    _G.UnitHonorLevel = nil
    _G.IsLoggedIn = function() return false end
    _G.date = function() return "20261203_120000" end
    _G.GetCVar = function(key) return cvars[key] end
    _G.SetCVar = function(key, value) cvars[key] = value end
    _G.StopSound = function(handle) stopped[#stopped + 1] = handle end
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() reads.quests = reads.quests + 1 return 0 end,
        GetInfo = function() end,
    }
    _G.SlashCmdList = {}
    assert(loadfile(framework .. "/core/systems/database.lua"))("RGX-Framework", RGX)
    function RGX.Addon()
        return { db = RGX:NewDatabase("BLUDB", {}), Emit = function() end }
    end
    local function load(path) return assert(loadfile(path))("BLU", {}) end
    load("core/core.lua")
    BLU.Print, BLU.PrintError = function() end, function(_, message) error(message) end
    BLU.ShowWelcomeMessage = function() end
    BLU.Loc = function(_, key) return key end
    load("core/catalogs/forever.lua")
    load("core/systems/database.lua")
    load("core/systems/migration.lua")
    load("core/systems/config.lua")
    load("core/systems/registry.lua")
    load("core/systems/loader.lua")
    local featurePaths = {}
    local manifest = assert(io.open("tools/consolidation/flavors/forever/BLU.xml", "rb"))
    for path in manifest:read("*a"):gmatch('<Script file="(modules/[^"]+)"') do
        if not path:find("modules/Debug/", 1, true) then featurePaths[#featurePaths + 1] = path end
    end
    manifest:close()
    for _, path in ipairs(featurePaths) do load(path) end
    BLU.Modules.registry.PlaySound = function(_, id, _, opts)
        played[#played + 1] = { id = id, trigger = opts and opts.triggerIdOverride }
        return true, #played
    end
    -- UI-only factories are seams; feature startup is never called directly.
    BLU.Modules.options = { Init = function()
        function BLU:OpenOptions() end
        function BLU:CreateOptionsPanel() self.OptionsPanel = {} end
    end }
    load("core/commands.lua")
    load("core/initialization.lua")
    local state = { events = events, subscriptions = subscriptions, timers = timers,
        played = played, stopped = stopped, cvars = cvars, reads = reads, BLU = BLU }
    function state:event(event, ...)
        clock = clock + 1
        local callbacks = {}
        for _, fn in pairs(events[event] or {}) do callbacks[#callbacks + 1] = fn end
        for _, fn in ipairs(callbacks) do fn(event, ...) end
    end
    function state:emit(topic, ...)
        if topic == "combat.OnEnter" then inCombat = true end
        if topic == "combat.OnLeave" then inCombat = false end
        local callbacks = {}
        for fn in pairs(subscriptions[topic] or {}) do callbacks[#callbacks + 1] = fn end
        for _, fn in ipairs(callbacks) do fn(...) end
    end
    function state:flush()
        local pending = {}
        for timer in pairs(timers) do pending[#pending + 1] = timer end
        for _, timer in ipairs(pending) do
            if timers[timer] then timers[timer] = nil timer.fn() end
        end
    end
    function state:switch(key, enabled)
        if BLU.SetSectionEnabled then return BLU:SetSectionEnabled(key, enabled) end
        BLU.db.modules[key] = enabled
        if enabled then return BLU:LoadModule("features", key) end
        return BLU:UnloadModule(key)
    end
    function state:resources()
        local n = 0
        for event, handlers in pairs(events) do
            if event ~= "PLAYER_LOGOUT" then n = n + count(handlers) end
        end
        for _, handlers in pairs(subscriptions) do n = n + count(handlers) end
        return n + count(timers)
    end
    function state:topic(topic) return count(subscriptions[topic]) end
    function state:login()
        self:event("PLAYER_LOGIN")
        self:event("PLAYER_ENTERING_WORLD")
    end
    return state
end
local keys = { "levelup", "quest", "reputation", "achievement", "combat", "encounter",
    "honorrank", "hardcore", "loot", "profession", "collectibles", "music" }
local function allOff()
    local flags = {}
    for _, key in ipairs(keys) do flags[key] = false end
    return flags
end

scenario("Legacy works through real login (audit bug 1)", function()
    local s = boot()
    s:login()
    s:event("ACHIEVEMENT_EARNED", 1, false)
    check(#s.played == 1 and s.played[1].id == "quest_default", "Legacy was not started at login")
end)
scenario("registration is not startup (audit bug 3)", function()
    local s = boot(allOff())
    check(not s.BLU.LoadedModules.loot and not s.BLU.LoadedModules.hardcore
        and not s.BLU.LoadedModules.collectibles, "registered modules were marked started")
end)
scenario("every section OFF-at-login -> ON -> OFF without reload", function()
    local s = boot(allOff())
    s:login()
    check(s:resources() == 0, "all-OFF login retained feature resources")
    for _, key in ipairs(keys) do
        s:switch(key, true)
        check(s:resources() > 0, key .. " did not start")
        s:switch(key, false)
        check(s:resources() == 0, key .. " did not stop")
    end
end)
scenario("20 cycles of every section retain no duplicate or orphan resources", function()
    local s = boot(allOff())
    s:login()
    for _, key in ipairs(keys) do
        local expected
        for i = 1, 20 do
            s:switch(key, true)
            expected = expected or s:resources()
            check(s:resources() == expected, key .. " stacked resources")
            s:switch(key, false)
            check(s:resources() == 0, key .. " leaked after cycle " .. i)
        end
    end
end)
scenario("Collections is independent of Loot (audit bug 2 already superseded)", function()
    local s = boot(allOff())
    s:login()
    s:switch("collectibles", true)
    check(s:topic("loot.OnItemLooted") == 0, "Collections started Loot")
    BLU.db.selectedSounds.appearance = "chosen_appearance"
    s:event("TRANSMOG_COLLECTION_SOURCE_ADDED", 1)
    check(#s.played == 1, "Collections has its own usable switch")
    s:switch("collectibles", false)
    s:event("TRANSMOG_COLLECTION_SOURCE_ADDED", 2)
    check(#s.played == 1, "Collections-off still played an appearance")
end)
scenario("Hardcore cleanup and 20 cycles (audit bugs 3 and 6)", function()
    local s = boot(allOff())
    s:login()
    for i = 1, 20 do
        s:switch("hardcore", true)
        check(count(s.events.PLAYER_DEAD) == 1, "Hardcore failed to start or stacked listeners")
        s:switch("hardcore", false)
        check(s:resources() == 0, "Hardcore left listeners behind")
    end
end)
scenario("profile switches reconcile resources (audit bug 4)", function()
    local s = boot()
    s:login()
    BLU.db._raw.profiles.Quiet = { enabled = true, modules = allOff(),
        bluCollectionsMigration = 1, bluCombatPagesMigration = 1 }
    check(BLU:LoadProfile("Quiet"), "profile load failed")
    check(s:resources() == 0, "Quiet profile did not stop features")
    check(BLU:LoadProfile("Default"), "profile restore failed")
    check(s:resources() > 0, "enabled profile did not restart features")
end)
scenario("global slash disable/enable and disabled-at-login (audit bug 5)", function()
    local s = boot()
    s:login()
    SlashCmdList.BLU("disable")
    check(s:resources() == 0, "global disable retained resources")
    SlashCmdList.BLU("enable")
    check(s:resources() > 0, "global enable did not restart features")
    s = boot(nil, true)
    s:login()
    check(s:resources() == 0, "disabled-at-login still started features")
end)
scenario("Combat / Encounters / Music subscriptions are isolated", function()
    local s = boot(allOff())
    s:login()
    s:switch("music", true)
    check(s:topic("combat.OnEnter") == 1 and s:topic("combat.OnEncounterStart") == 1, "Music lacks its own lifecycle")
    check(s:topic("combat.OnLowHealth") == 0 and s:topic("combat.OnCrit") == 0, "Music started unrelated Combat callbacks")
    s:switch("encounter", true)
    check(s:topic("combat.OnEncounterEnd") == 2, "Encounters lacks its own subscription")
    s:switch("combat", true)
    check(s:topic("combat.OnLowHealth") == 1, "Combat did not subscribe")
    s:switch("combat", false)
    check(s:topic("combat.OnLowHealth") == 0 and s:topic("combat.OnEncounterEnd") == 2, "Combat-off affected other sections")
    s:switch("encounter", false)
    check(s:topic("combat.OnEncounterEnd") == 1, "Encounter-off affected Music")
    s:switch("music", false)
    check(s:resources() == 0, "Music-off left resources")
end)
scenario("pending timers and per-section caches are released", function()
    local s = boot()
    s:login()
    s:event("UPDATE_FACTION")
    s:event("QUEST_COMPLETE")
    s:event("HONOR_XP_UPDATE")
    check(count(s.timers) > 0, "scenario did not queue any work")
    SlashCmdList.BLU("disable")
    local beforeFactions, beforeQuests = s.reads.factions, s.reads.quests
    check(s:resources() == 0, "disabled timers/listeners remain")
    s:flush()
    check(s.reads.factions == beforeFactions and s.reads.quests == beforeQuests, "stale timer scanned after disable")
    check(not next(BLU.Modules.quest.objectiveProgressCache) and not next(BLU.Modules.reputation.reputationData),
        "feature caches survive stop")
end)
scenario("stale queued work cannot scan after OFF -> ON", function()
    local s = boot()
    s:login()
    s:event("UPDATE_FACTION")
    s:event("QUEST_COMPLETE")
    s:event("HONOR_XP_UPDATE")
    local stale = {}
    for timer in pairs(s.timers) do stale[#stale + 1] = timer.fn end
    SlashCmdList.BLU("disable")
    SlashCmdList.BLU("enable")
    local factions = s.reads.factions
    for _, fn in ipairs(stale) do fn() end
    check(s.reads.factions == factions, "old generation scanned the restarted section")
end)
scenario("all-OFF gameplay events do no BLU feature reads", function()
    local s = boot(allOff())
    s:login()
    for _, event in ipairs({ "UNIT_HEALTH", "UNIT_POWER_UPDATE", "UNIT_AURA", "UNIT_SPELLCAST_START",
        "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "UPDATE_FACTION" }) do s:event(event, "player") end
    check(s.reads.quests == 0 and s.reads.factions == 0 and s.reads.auras == 0,
        "all-OFF gameplay still read feature state")
    check(s:resources() == 0, "all-OFF gameplay created feature resources")
    BLU:LoadModule("features", "quest")
    BLU:LoadModulesFromSettings()
    BLU:ReloadModules()
    check(s:resources() == 0, "legacy loader helpers bypassed OFF switches")
end)
scenario("Music-off stops immediately; Encounter/Combat toggles do not stop it", function()
    local s = boot(allOff())
    s:login()
    BLU.db.combat = { selectedSounds = { combat_music_track = "long", combat_boss_music_track = "boss" } }
    BLU.Modules.registry.GetSound = function() return { duration = 100 } end
    s:switch("music", true)
    s:emit("combat.OnEnter")
    s:flush()
    check(s.cvars.Sound_EnableAmbience == "0", "Music did not mute ambience")
    s:emit("combat.OnEncounterStart")
    check(s.played[#s.played].id == "boss", "boss music did not replace general music independently")
    s:switch("combat", true) s:switch("combat", false)
    s:switch("encounter", true) s:switch("encounter", false)
    check(s.cvars.Sound_EnableAmbience == "0", "unrelated switches stopped Music")
    s:switch("music", false)
    check(s.cvars.Sound_EnableAmbience == "1" and #s.stopped >= 2, "Music-off did not stop and restore")
    check(s:resources() == 0, "Music restart timer survived stop")
end)
scenario("copy/reset/import use actual framework profile notifications", function()
    local s = boot(allOff())
    s:login()
    check(BLU:CopyProfile("Default", "Quiet Copy"), "copy failed")
    check(s:resources() == 0, "copy ignored OFF switches")
    BLU.Modules.config:ResetToDefaults()
    check(s:resources() > 0, "reset failed to start default-enabled sections")
    RGXFramework.DeserializeTable = function() return { enabled = true, modules = allOff(),
        bluCollectionsMigration = 1, bluCombatPagesMigration = 1 } end
    local importCallback
    RGXFramework.ShowImportDialog = function(_, _, callback) importCallback = callback end
    BLU:ShowImportDialog()
    check(type(importCallback) == "function", "import dialog has no callback")
    importCallback("fake serialization")
    check(s:resources() == 0, "import ignored OFF switches")
end)
scenario("real header switches never overwrite a physical owner's setting", function()
    local s = boot(allOff())
    s:login()
    local function widget()
        local w = { scripts = {} }
        function w:SetScript(event, fn) self.scripts[event] = fn end
        function w:IsVisible() return true end
        function w:CreateTexture() return widget() end
        function w:CreateFontString() return widget() end
        return setmetatable(w, { __index = function(_, key)
            if key:find("^Set") or key == "ClearAllPoints" or key == "EnableMouse" or key == "Hide" then
                return function() end
            end
        end })
    end
    _G.CreateFrame = widget
    BLU.Modules.design = { Backdrops = { Solid = {} }, Colors = { Primary = { 0, 1, 1 } } }
    BLU.Color = function(_, ...) return ... end
    BLU.Hex = function() return "" end
    assert(loadfile("core/interface/options/tabs.lua"))("BLU")
    local header = BLU.CreatePageHeader(widget(), { module = "music", loadName = "combat" })
    header.Refresh()
    check(not BLU.db.modules.combat and not BLU.db.modules.music, "render mutated settings")
    header.toggle.scripts.OnClick()
    check(BLU.db.modules.music and not BLU.db.modules.combat, "Music click changed Combat flag")
    check(s:topic("combat.OnLowHealth") == 0, "Music header started Combat")
    header.toggle.scripts.OnClick()
    s:flush()
    check(s:resources() == 0, "Music header OFF left resources")
end)
scenario("profile replacement clears stale baselines and restores selected music", function()
    local s = boot(allOff())
    s:login()
    BLU.db.combat = { selectedSounds = { combat_music_track = "old" }, soundVolumes = { combat_music_track = "low" } }
    BLU.Modules.registry.GetSound = function() return { duration = 100 } end
    s:switch("music", true)
    s:emit("combat.OnEnter")
    s:flush()
    check(s.played[#s.played].id == "old", "old profile track did not start")
    BLU.db._raw.profiles.New = { enabled = true, modules = allOff(),
        bluCollectionsMigration = 1, bluCombatPagesMigration = 1,
        combat = { selectedSounds = { combat_music_track = "new" }, soundVolumes = { combat_music_track = "high" } } }
    BLU.db._raw.profiles.New.modules.music = true
    BLU:LoadProfile("New")
    s:flush()
    check(s.played[#s.played].id == "new" and #s.stopped > 0, "profile switch retained old music")
    check(BLU.db.combat.soundVolumes.combat_music_track == "high", "profile volume was changed")
    s:emit("combat.OnLeave")
    check(s.cvars.Sound_EnableAmbience == "1" and count(s.timers) == 0, "leave failed to stop current track/restart")
end)
for _, failure in ipairs(failures) do io.stderr:write("FAIL ", failure, "\n") end
print("FOREVER SECTION LIFECYCLE: " .. passed .. " passed, " .. #failures .. " failed")
assert(#failures == 0, "Forever section lifecycle regressions")
