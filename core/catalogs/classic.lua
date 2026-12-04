-- Classic content and legacy-schema adapter for the shared BLU runtime.
local BLU = _G.BLU

-- data/sounds.lua soundOptions indexes in BLU_Classic v1.4.4.
local LEGACY_SOUNDS = {
    [1] = "default", [2] = "random",
    [3] = "altered_beast", [4] = "assassins_creed", [5] = "castlevania",
    [6] = "diablo_2", [7] = "dragon_quest", [8] = "dota_2",
    [9] = "elden_ring_1", [10] = "elden_ring_2", [11] = "elden_ring_3",
    [12] = "elden_ring_4", [13] = "elden_ring_5", [14] = "elden_ring_6",
    [15] = "everquest", [16] = "fallout_new_vegas", [17] = "fallout_3",
    [18] = "final_fantasy", [19] = "fire_emblem", [20] = "fire_emblem_awakening",
    [21] = "fly_for_fun", [22] = "fortnite", [23] = "gta_san_andreas",
    [24] = "kingdom_hearts_3", [25] = "kirby_1", [26] = "kirby_2",
    [27] = "league_of_legends", [28] = "legend_of_zelda", [29] = "maplestory",
    [30] = "metalgear_solid", [31] = "minecraft", [32] = "modern_warfare_2",
    [33] = "morrowind", [34] = "old_school_runescape", [35] = "palworld",
    [36] = "path_of_exile", [37] = "pokemon", [38] = "ragnarok_online",
    [39] = "shining_force_2", [40] = "shining_force_3_1", [41] = "shining_force_3_2",
    [42] = "shining_force_3_3", [43] = "shining_force_3_4", [44] = "shining_force_3_5",
    [45] = "shining_force_3_6", [46] = "shining_force_3_7", [47] = "shining_force_3_8",
    [48] = "shining_force_3_9", [49] = "shining_force_3_10", [50] = "shining_force_3_11",
    [51] = "skyrim", [52] = "sonic_the_hedgehog", [53] = "spyro_the_dragon",
    [54] = "super_mario_bros_3", [55] = "warcraft_3", [56] = "warcraft_3_2",
    [57] = "warcraft_3_3", [58] = "witcher_3_1", [59] = "witcher_3_2",
}
local LEGACY_VOLUMES = { [0] = "none", [1] = "low", [2] = "medium", [3] = "high" }

local PRIMARY_KEYS = {
    LevelSoundSelect = "levelup",
    QuestAcceptSoundSelect = "questaccept",
    QuestSoundSelect = "questturnin",
    RepSoundSelect = "reputation",
}
local COMBAT_KEYS = {
    CombatStartSoundSelect = "combat_start_sound",
    CombatEndSoundSelect = "combat_end_sound",
    LowHealthSoundSelect = "low_health",
    ExecuteWindowSoundSelect = "execute_window",
    CritHitSoundSelect = "critical_hit",
    CritHealSoundSelect = "critical_heal",
    ResourceCappedSoundSelect = "resource_capped",
    ResourceLowSoundSelect = "resource_low",
    TargetLostSoundSelect = "target_lost",
    EncounterEndSoundSelect = "encounterend",
    EncounterVictorySoundSelect = "encountervictory",
}
local TRIGGER_KEYS = {
    PvPRankUpSoundSelect = "honorrank",
    DeathSelfSoundSelect = "death_self",
    DeathPartySoundSelect = "death_party",
    DeathRaidSoundSelect = "death_raid",
    DeathOtherSoundSelect = "death_other",
    MountLearnedSoundSelect = "mount",
    ToyLearnedSoundSelect = "toy",
    LootUncommonSoundSelect = "lootuncommon",
    LootRareSoundSelect = "lootrare",
    LootEpicSoundSelect = "lootopepic",
    LootLegendarySoundSelect = "lootlegendary",
    LootCoinSoundSelect = "lootcoin",
}

local function NormalizePath(path)
    return type(path) == "string" and path:gsub("/", "\\") or nil
end

-- Classic selections must not depend on the position of auto-detected sounds.
-- The same identity function is used by migration and custom registration.
local function CustomSoundID(path)
    return "user_custom_sounds:path:" .. NormalizePath(path):lower()
end

local function ConvertSound(value)
    if type(value) == "number" then
        if value == 0 then return "None" end
        return LEGACY_SOUNDS[value] or "None"
    end
    if type(value) ~= "string" then return value end
    local path = value:match("^custom:(.+)$")
    if not path then return value end
    -- Missing files retain an unresolved identity for recovery, never another
    -- sound's numeric slot or a silently substituted None selection.
    return CustomSoundID(path)
end

local function TransformClassicProfile(profile)
    profile.selectedSounds = profile.selectedSounds or {}
    profile.soundVolumes = profile.soundVolumes or {}
    profile.soundChannels = profile.soundChannels or {}
    profile.combat = profile.combat or {}
    profile.combat.selectedSounds = profile.combat.selectedSounds or {}
    profile.combat.soundVolumes = profile.combat.soundVolumes or {}

    local function Move(oldKey, category, combat)
        local value = profile[oldKey]
        if value == nil then return end
        local volumeKey = oldKey:gsub("SoundSelect$", "Volume")
        local selections = combat and profile.combat.selectedSounds or profile.selectedSounds
        local volumes = combat and profile.combat.soundVolumes or profile.soundVolumes
        selections[category] = ConvertSound(value)
        local volume = profile[volumeKey]
        if volume ~= nil then
            volumes[category] = LEGACY_VOLUMES[tonumber(volume)] or "medium"
            profile[volumeKey] = nil
        end
        profile[oldKey] = nil
    end

    for oldKey, category in pairs(PRIMARY_KEYS) do Move(oldKey, category, false) end
    for oldKey, category in pairs(COMBAT_KEYS) do Move(oldKey, category, true) end
    for oldKey, category in pairs(TRIGGER_KEYS) do Move(oldKey, category, false) end

    if profile.modules and profile.modules.honor ~= nil then
        if profile.modules.honorrank == nil then profile.modules.honorrank = profile.modules.honor end
        profile.modules.honor = nil
    end
    if profile.functionsHalted ~= nil then
        if profile.enabled == nil then profile.enabled = not profile.functionsHalted end
        profile.functionsHalted = nil
    end
    return profile
end

BLU.Catalog = {
    target = "classic",
    legacySavedVariables = { "BLUClassicDB" },
    legacyKeyMap = {
        classicMinimapIconEnabled = "minimapIconEnabled",
        classicMinimapAngle = "minimapAngle",
    },
    legacyProfileTransform = TransformClassicProfile,
    customSoundID = CustomSoundID,

    muteSoundIDs = { 569593, 568016, 567400, 567439 },
    lootChatEvents = true,
    collectibleEvents = { mount = "NEW_MOUNT_ADDED", toy = "NEW_TOY_ADDED" },

    combatOffensivePage = 2,
    combatPageTabs = { "Combat", "Offensive", "Defensive", "Control", "Encounters" },
    combatTriggerPages = {
        {
            { id = "combat_start_sound", title = "Enter Combat" },
            { id = "combat_end_sound", title = "Leave Combat" },
        },
        {
            { id = "execute_window", title = "Execute Window Sound" },
            { id = "critical_hit", title = "Critical Hit Sound" },
            { id = "critical_heal", title = "Your Critical Heals" },
        },
        {
            { id = "low_health", title = "Low Health Sound (< 35%)" },
            { id = "resource_low", title = "Low Resource Sound (< 20%)" },
            { id = "resource_capped", title = "Resource Capped Sound" },
        },
        {
            { id = "target_lost", title = "Target Lost Sound" },
        },
        {
            { id = "encounterstart", title = "Boss Encounter Start Sound" },
            { id = "encounterend", title = "Boss Encounter End (Victory or Wipe)" },
            { id = "encountervictory", title = "Boss Encounter Victory Sound" },
        },
    },

    optionIcons = {
        reputation = "Interface\\Icons\\INV_Misc_Book_11",
        honorrank = "Interface\\Icons\\INV_Jewelry_TrinketPVP_01",
    },

    profileDefaults = {
        modules = { combat = true, honorrank = true, loot = true, collectibles = true, hardcore = true },
        selectedSounds = {
            levelup = "kingdom_hearts_3", questaccept = "kirby_2",
            questturnin = "kirby_1", reputation = "everquest",
            questcomplete = "None", questprogress = "None", honorrank = "None",
            death_self = "None", death_party = "None", death_raid = "None", death_other = "None",
            mount = "None", toy = "None",
            lootuncommon = "None", lootrare = "None", lootopepic = "None",
            lootlegendary = "None", lootcoin = "None",
        },
        soundVolumes = {
            death_self = "medium", death_party = "medium", death_raid = "medium", death_other = "medium",
            mount = "medium", toy = "medium", honorrank = "medium",
            lootuncommon = "medium", lootrare = "medium", lootopepic = "medium",
            lootlegendary = "medium", lootcoin = "medium",
        },
        soundChannels = {
            death_self = "Master", death_party = "Master", death_raid = "Master", death_other = "Master",
            mount = "Master", toy = "Master", honorrank = "Master",
            lootuncommon = "Master", lootrare = "Master", lootopepic = "Master",
            lootlegendary = "Master", lootcoin = "Master",
        },
    },

    defaultSounds = {
        levelup = "level_default", quest = "quest_default",
        questaccept = "quest_accept_default", questcomplete = "quest_complete_default",
        questturnin = "quest_turnin_default", questprogress = "quest_progress_default",
        reputation = "rep_default", honorrank = "honor_default",
        death_self = "level_default", death_party = "level_default",
        death_raid = "level_default", death_other = "level_default",
        mount = "mount_default", toy = "toy_default",
        lootuncommon = "level_default", lootrare = "level_default",
        lootopepic = "level_default", lootlegendary = "level_default", lootcoin = "level_default",
    },
    categoryModules = {
        questaccept = "quest", questcomplete = "quest", questturnin = "quest", questprogress = "quest",
        honorrank = "honorrank",
        death_self = "hardcore", death_party = "hardcore", death_raid = "hardcore", death_other = "hardcore",
        mount = "collectibles", toy = "collectibles",
        lootuncommon = "loot", lootrare = "loot", lootopepic = "loot",
        lootlegendary = "loot", lootcoin = "loot",
    },
    moduleAliases = {
        levelup = "levelup", quest = "quest", combat = "combat", reputation = "reputation",
        honor = "honor", honorrank = "honor", loot = "loot", collectibles = "collectibles", hardcore = "hardcore",
        questaccept = "quest", questcomplete = "quest", questturnin = "quest", questprogress = "quest",
        death_self = "hardcore", death_party = "hardcore", death_raid = "hardcore", death_other = "hardcore",
        mount = "collectibles", toy = "collectibles",
        lootuncommon = "loot", lootrare = "loot", lootopepic = "loot", lootlegendary = "loot", lootcoin = "loot",
    },
    modules = {
        "quest", "combat", "levelup", "reputation",
        "honor", "loot", "collectibles", "hardcore",
    },
}

-- Era and Anniversary do not expose Mists' achievement or pet-battle feature
-- set. The shared Classic package keeps those modules dormant on older rulesets.
local interface = type(GetBuildInfo) == "function" and select(4, GetBuildInfo()) or 0
local mists = interface >= 50000 and interface < 60000
BLU.Catalog.hasAchievements = mists
BLU.Catalog.hasBattlePets = mists
if mists then
    local catalog = BLU.Catalog
    catalog.profileDefaults.modules.achievement = true
    catalog.profileDefaults.modules.battlepet = true
    for _, category in ipairs({ "achievement", "achievementprogress", "battlepet", "petcapture" }) do
        catalog.profileDefaults.selectedSounds[category] = "None"
        catalog.profileDefaults.soundVolumes[category] = "medium"
        catalog.profileDefaults.soundChannels[category] = "Master"
    end
    catalog.defaultSounds.achievement = "achievement_default"
    catalog.defaultSounds.achievementprogress = "achievement_progress_default"
    catalog.defaultSounds.battlepet = "battle_pet_level_default"
    catalog.defaultSounds.petcapture = "pet_capture_default"
    catalog.categoryModules.achievementprogress = "achievement"
    catalog.categoryModules.petcapture = "battlepet"
    catalog.moduleAliases.achievement = "achievement"
    catalog.moduleAliases.achievementprogress = "achievement"
    catalog.moduleAliases.battlepet = "battlepet"
    catalog.moduleAliases.petcapture = "battlepet"

    -- Mists uses the full shared Combat page set instead of the reduced
    -- Classic subset. Target Lost shares Control with Interrupt, and both
    -- music controls keep their standard page.
    catalog.combatOffensivePage = 2
    catalog.combatPageTabs = { "Combat", "Offensive", "Defensive", "Control", "Encounters", "Music" }
    catalog.combatTriggerPages = {
        {
            { id = "combat_start_sound", title = "Enter Combat" },
            { id = "combat_end_sound", title = "Leave Combat" },
        },
        {
            { id = "lust_sound", title = "Lust / Heroism Sound" },
            { id = "power_infusion", title = "Power Infusion Sound" },
            { id = "execute_window", title = "Execute Window Sound (target < 20%)" },
            { id = "critical_hit", title = "Critical Hit Sound" },
            { id = "critical_heal", title = "Your Critical Heals" },
        },
        {
            { id = "low_health", title = "Low Health Sound (< 35%)" },
            { id = "resource_low", title = "Low Resource Sound (< 20%)" },
            { id = "resource_capped", title = "Resource Capped Sound" },
            { id = "critical_heal_received", title = "Critical Heals On You" },
        },
        {
            { id = "interrupt", title = "Interrupt Sound" },
            { id = "target_lost", title = "Target Lost Sound" },
        },
        {
            { id = "encounterstart", title = "Boss Encounter Start Sound" },
            { id = "encounterend", title = "Boss Encounter End (Victory or Wipe)" },
            { id = "encountervictory", title = "Boss Encounter Victory Sound" },
        },
        {
            { id = "combat_music_track", title = "Combat Music (General)" },
            { id = "combat_boss_music_track", title = "Combat Music (Boss)" },
        },
    }
    table.insert(catalog.modules, "achievement")
    table.insert(catalog.modules, "battlepet")
end
