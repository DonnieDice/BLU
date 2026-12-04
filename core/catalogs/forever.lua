-- Approved Forever content for the same shared runtime.
-- Package integration and legacy DB migration remain separate release gates.
local BLU = _G.BLU
BLU.Catalog = {
    target = "forever",
    -- The pre-consolidation Forever addon writes BLUForeverDB. When that folder
    -- is still installed for one login, the shared database adopts it once.
    legacySavedVariables = { "BLUForeverDB" },
    additionalMuteSoundIDs = { 73919 }, -- UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST
    appearanceCategory = "appearance",
    -- Forever-only settings live in the catalog so the Retail package keeps its
    -- existing defaults untouched.
    profileDefaults = {
        modules = { hardcore = true, profession = true, encounter = true, music = true },
        selectedSounds = {
            death_self = "None", death_party = "None",
            death_raid = "None", death_other = "None",
            profession_skillup = "None", recipe_learned = "None",
            appearance = "None", mount = "None", toy = "None", pet = "None",
        },
        soundVolumes = {
            death_self = "medium", death_party = "medium",
            death_raid = "medium", death_other = "medium",
            profession_skillup = "medium", recipe_learned = "medium",
            appearance = "medium", mount = "medium", toy = "medium", pet = "medium",
        },
        soundChannels = {
            death_self = "Master", death_party = "Master",
            death_raid = "Master", death_other = "Master",
            profession_skillup = "Master", recipe_learned = "Master",
            appearance = "Master", mount = "Master", toy = "Master", pet = "Master",
        },
    },
    defaultSounds = {
        achievement = "quest_default", achievementprogress = "quest_progress_default",
        levelup = "level_default", quest = "quest_default",
        questcomplete = "quest_complete_default", questaccept = "quest_accept_default",
        questturnin = "quest_turnin_default", reputation = "rep_default",
        factiondiscovery = "rep_default", honorrank = "honor_default",
        death_self = "level_default", death_party = "level_default",
        death_raid = "level_default", death_other = "level_default",
        profession_skillup = "level_default", recipe_learned = "quest_complete_default",
        appearance = "transmog_default", mount = "mount_default",
        toy = "toy_default", pet = "pet_default",
    },
    categoryModules = {},
    moduleAliases = {},
    modules = {},
    combatOffensivePage = 2,
    combatPageTabs = { "Combat", "Offensive", "Defensive", "Control" },
    combatTriggerPages = {
        {
            { id = "combat_start_sound", title = "Enter Combat" },
            { id = "combat_end_sound", title = "Leave Combat" },
        },
        {
            { id = "lust_sound", title = "Lust / Heroism Sound" },
            { id = "power_infusion", title = "Power Infusion Sound" },
            { id = "proc_trigger", title = "Proc Trigger" },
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
    },
    standaloneCombatPages = {
        encounters = {
            title = "Boss Encounters",
            description = "Sounds for boss encounter results",
            module = "encounter",
            loadName = "combat",
            icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
            triggers = {
                { id = "encounterstart", title = "Boss Encounter Start Sound" },
                { id = "encounterend", title = "Boss Encounter End (Victory or Wipe)" },
                { id = "encountervictory", title = "Boss Encounter Victory Sound" },
            },
        },
        music = {
            title = "Music",
            description = "Music that plays while you fight",
            module = "music",
            loadName = "combat",
            icon = "Interface\\Icons\\INV_Misc_Note_05",
            triggers = {
                { id = "combat_music_track", title = "Combat Music (General)" },
                { id = "combat_boss_music_track", title = "Combat Music (Boss)" },
            },
        },
    },
    -- One section inventory owns switch keys, legacy flags, categories and
    -- runtime owners. Combat's child controllers share its file, not resources.
    sections = {
        { key = "quest", module = "quest", legacy = "enableQuest",
            categories = { "questaccept", "questcomplete", "questturnin", "questprogress" } },
        { key = "combat", module = "combat", categories = { "proc_trigger" } },
        { key = "levelup", module = "levelup", legacy = "enableLevelUp" },
        { key = "reputation", module = "reputation", legacy = "enableReputation",
            categories = { "factiondiscovery" } },
        { key = "honorrank", module = "honor", legacy = "enableHonorRank",
            categories = { "honorgain", "pvpvictory" } },
        { key = "loot", module = "loot", categories = { "lootitem", "recipeloot" } },
        { key = "collectibles", module = "collectibles", categories = { "appearance", "mount", "pet", "toy" } },
        { key = "hardcore", module = "hardcore", categories = {
            death_self = "hardcore", death_party = "hardcore",
            death_raid = "hardcore", death_other = "hardcore",
        } },
        { key = "profession", module = "profession", categories = {
            profession_skillup = "profession", recipe_learned = "profession",
        } },
        { key = "achievement", module = "achievement", legacy = "enableAchievement",
            categories = { "achievementprogress" } },
        { key = "encounter", module = "combat", controller = "encounter" },
        { key = "music", module = "combat", controller = "music" },
    },
}

-- Compatibility maps are projections, never independently maintained lists.
local catalog = BLU.Catalog
catalog.modules, catalog.moduleAliases, catalog.categoryModules = {}, {}, {}
catalog.sectionByKey, catalog.sectionByAlias, catalog.panelModules = {}, {}, {}
BLU.ModuleSettingKeys, BLU.ModuleLegacyToggles = {}, {}
local seen = {}
for _, section in ipairs(catalog.sections) do
    catalog.sectionByKey[section.key] = section
    catalog.sectionByAlias[section.key] = section
    catalog.moduleAliases[section.key] = section.module
    catalog.panelModules[section.key] = section.controller or section.module
    if not seen[section.module] then
        seen[section.module] = true
        catalog.modules[#catalog.modules + 1] = section.module
        catalog.moduleAliases[section.module] = section.module
        catalog.sectionByAlias[section.module] = section
        BLU.ModuleSettingKeys[section.module] = section.key
        BLU.ModuleLegacyToggles[section.module] = section.legacy
    end
    for key, value in pairs(section.categories or {}) do
        local category = type(key) == "number" and value or key
        assert(type(key) == "number" or value == section.key, "BLU category must belong to its section")
        catalog.categoryModules[category] = section.key
        catalog.moduleAliases[category] = section.module
        catalog.sectionByAlias[category] = section
        catalog.panelModules[category] = section.controller or section.module
    end
end
local function ownTriggers(sectionKey, rows)
    for _, row in ipairs(rows) do
        catalog.categoryModules[row.id] = sectionKey
        catalog.sectionByAlias[row.id] = catalog.sectionByKey[sectionKey]
    end
end
for _, rows in ipairs(catalog.combatTriggerPages) do ownTriggers("combat", rows) end
for _, page in pairs(catalog.standaloneCombatPages) do ownTriggers(page.module, page.triggers) end
