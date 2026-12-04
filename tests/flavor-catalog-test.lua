-- Both content catalogs exercise the same registry/loader code.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end
local function count(values)
    local n = 0
    for _ in pairs(values) do n = n + 1 end
    return n
end
local clock = 100
_G.GetTime = function() return clock end

for _, target in ipairs({ "retail", "forever" }) do
    local played = {}
    _G.BLU = {
        Modules = {},
        ModuleSettingKeys = { honor = "honorrank" },
        db = { enabled = true, modules = {}, selectedSounds = {} },
        PrintDebug = function() end,
    }
    assert(loadfile("core/catalogs/" .. target .. ".lua"))("BLU")
    local catalog = BLU.Catalog
    assert(catalog.target == target)
    assert(loadfile("core/systems/registry.lua"))("BLU")
    local registry = BLU.SoundRegistry
    registry.PlaySound = function(_, id)
        played[#played + 1] = id
        return true
    end
    assert(registry:PlayCategorySound("achievement"))
    assert(played[1] == (target == "retail" and "achievement_default" or "quest_default"),
        "the shared registry resolves the selected flavor's default, not another client's")
    clock = clock + 1
    BLU.db.selectedSounds.levelup = "None"
    assert(not registry:PlayCategorySound("levelup"), "explicit None stays silent")
    assert(#played == 1, "disabled selections never fall back to another sound")
    BLU.db.modules.quest = false
    clock = clock + 1
    assert(not registry:PlayCategorySound("questaccept"), "catalog category ownership gates playback")
    assert(#played == 1)

    if target == "retail" then
        assert(count(catalog.defaultSounds) == 24, "retain all Retail default sound mappings")
        assert(catalog.defaultSounds.housingdecorcollected == "housing_decor_default")
        assert(catalog.moduleAliases.petcapture == "battlepet")
        assert(#catalog.modules == 12 and catalog.modules[2] == "combat"
            and catalog.modules[12] == "collectibles",
            "Retail uses one complete module inventory for startup and settings reload")
    else
        assert(catalog.defaultSounds.recipe_learned == "quest_complete_default")
        assert(catalog.categoryModules.recipeloot == "loot")
        assert(catalog.moduleAliases.profession_skillup == "profession")
        assert(catalog.appearanceCategory == "appearance"
            and catalog.additionalMuteSoundIDs[1] == 73919,
            "Forever preserves its appearance key and mutes the verified recipe-learned toast")
        for _, category in ipairs({ "appearance", "mount", "toy", "pet" }) do
            assert(catalog.defaultSounds[category], category .. " has a BLU default")
            assert(catalog.categoryModules[category] == "collectibles", category .. " has Collections ownership")
            assert(catalog.moduleAliases[category] == "collectibles", category .. " has a loader alias")
            assert(catalog.profileDefaults.selectedSounds[category] == "None", category .. " starts explicitly silent")
            assert(catalog.profileDefaults.soundVolumes[category] == "medium", category .. " has a volume default")
            assert(catalog.profileDefaults.soundChannels[category] == "Master", category .. " has a channel default")
        end
        assert(#catalog.combatPageTabs == 4 and catalog.combatPageTabs[4] == "Control"
            and catalog.combatTriggerPages[4][2].id == "target_lost",
            "Forever keeps Target Lost under Crowd Control in the four-page Combat bar")
        local encounters = catalog.standaloneCombatPages.encounters
        local music = catalog.standaloneCombatPages.music
        assert(#encounters.triggers == 3 and encounters.triggers[1].id == "encounterstart"
            and encounters.triggers[2].id == "encounterend" and encounters.triggers[3].id == "encountervictory",
            "every existing Encounters row moves intact, including the out-of-scope start trigger")
        assert(encounters.description == "Sounds for boss encounter results"
            and encounters.module == "encounter" and encounters.loadName == "combat",
            "Encounter options share the existing runtime owner without sharing its enable flag")
        assert(#music.triggers == 2 and music.triggers[1].id == "combat_music_track"
            and music.triggers[2].id == "combat_boss_music_track"
            and music.description == "Music that plays while you fight"
            and music.module == "music" and music.loadName == "combat",
            "Music rows move intact with independent enable ownership")
        assert(catalog.profileDefaults.modules.encounter == true
            and catalog.profileDefaults.modules.music == true,
            "reset and copied profiles include both new enable flags")
        assert(catalog.defaultSounds.housingdecorcollected == nil
            and catalog.moduleAliases.battlepet == nil,
            "Forever's catalog contains no Retail-only feature aliases")
        local unsupported = { battlepet = true, delve = true, renown = true, tradingpost = true, housing = true }
        assert(#catalog.modules == 10, "Forever lists every module it ships")
        for _, name in ipairs(catalog.modules) do
            assert(not unsupported[name], "Forever's shared inventory must not request " .. name)
        end
        for _, name in ipairs({ "loot", "collectibles", "hardcore", "combat" }) do
            local found = false
            for _, candidate in ipairs(catalog.modules) do
                if candidate == name then found = true end
            end
            assert(found, "Forever settings reload must reconcile " .. name)
        end
    end

    -- Use the real loader and prove catalog aliases resolve to a concrete owner.
    assert(loadfile("core/systems/loader.lua"))("BLU")
    local initialized = 0
    BLU.Modules.quest = { Init = function() initialized = initialized + 1 end }
    assert(BLU:LoadModule("features", "questaccept"))
    assert(initialized == 1)
    assert(BLU:LoadModule("features", "questcomplete"))
    assert(initialized == 1, "two aliases do not initialize the same feature twice")
end

local xml = read("BLU.xml")
local catalogAt = assert(xml:find('file="core/catalogs/retail.lua"', 1, true))
local registryAt = assert(xml:find('file="core/systems/registry.lua"', 1, true))
assert(catalogAt < registryAt, "the active manifest loads the content catalog before shared consumers")

for _, path in ipairs({ "BLU.xml", "tools/consolidation/flavors/forever/BLU.xml", "tools/consolidation/flavors/classic/BLU.xml" }) do
    local manifest = read(path)
    local builderAt = assert(manifest:find('file="core/interface/options/reputation.lua"', 1, true), path .. " loads the reputation builder")
    local panelAt = assert(manifest:find('file="core/interface/options/sound_panel.lua"', 1, true))
    assert(builderAt < panelAt, path .. " loads the reputation builder before its consumer")
end

for _, case in ipairs({
    { interface = 11509, mists = false },
    { interface = 20506, mists = false },
    { interface = 50504, mists = true },
}) do
    _G.GetBuildInfo = function() return "test", "test", "test", case.interface end
    _G.BLU = {}
    assert(loadfile("core/catalogs/classic.lua"))("BLU")
    local classic = BLU.Catalog
    assert(classic.hasAchievements == case.mists and classic.hasBattlePets == case.mists,
        "Mists-only features stay out of Era and Anniversary")
    assert((classic.moduleAliases.battlepet ~= nil) == case.mists)
    assert((classic.moduleAliases.achievement ~= nil) == case.mists)
    assert(not classic.optionIcons or classic.optionIcons.levelup == nil,
        "Classic inherits the shared Level Up icon used by the other clients")
    if case.mists then
        assert(classic.defaultSounds.battlepet == "battle_pet_level_default")
        assert(classic.defaultSounds.petcapture == "pet_capture_default")
        assert(classic.defaultSounds.achievement == "achievement_default")
        assert(classic.categoryModules.petcapture == "battlepet")
        assert(#classic.combatPageTabs == 6 and #classic.combatTriggerPages == 6,
            "Mists exposes every shared Combat page")
        assert(classic.combatPageTabs[6] == "Music"
            and classic.combatTriggerPages[6][1].id == "combat_music_track"
            and classic.combatTriggerPages[6][2].id == "combat_boss_music_track",
            "Mists includes general and boss combat music")
        assert(classic.combatTriggerPages[4][2].id == "target_lost",
            "the Classic Target Lost trigger moves to Control without being dropped")
        assert(classic.combatTriggerPages[5][1].id == "encounterstart"
            and classic.combatPageTabs[5] == "Encounters",
            "Mists exposes Boss Encounter Start beside End and Victory")
    else
        assert(#classic.combatPageTabs == 5 and #classic.combatTriggerPages == 5,
            "Era and Anniversary retain their reduced options in the shared one-home pages")
        assert(classic.combatTriggerPages[4][1].id == "target_lost"
            and classic.combatTriggerPages[5][1].id == "encounterstart",
            "reduced Classic keeps Target Lost and Boss Encounter Start in their proper homes")
    end
end
print("FLAVOR CATALOG OK (shared registry/loader, distinct defaults, ownership, None, init dedup, Classic feature gates)")
