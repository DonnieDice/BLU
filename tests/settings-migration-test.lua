-- Per-flavor settings adoption moves a legacy SavedVariables profile store into
-- the canonical database exactly once, without overwriting either side.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end

local migrationChunk = assert(loadstring(read("core/systems/migration.lua"), "migration.lua"))
_G.time = function() return 1234 end

local function newBlu(catalog, raw)
    local BLU = {
        Modules = {
            config = { defaults = { profile = { enabled = true } } },
        },
        Catalog = catalog,
        db = {
            _raw = raw,
            RegisterDefaults = function(self, defaults) self.defaults = defaults end,
        },
        printed = {},
        debugged = 0,
    }
    function BLU:PrintDebug() self.debugged = self.debugged + 1 end
    function BLU:Print(message) self.printed[#self.printed + 1] = message end
    return BLU
end

local function run(BLU)
    _G.BLU = BLU
    migrationChunk("BLU")
    assert(BLU.Modules.migration, "migration module registers itself")
    BLU.Modules.migration:Init()
    return BLU
end

local function freshRaw()
    return {
        profiles = { Default = { currentProfile = "Default" } },
        activeProfile = "Default",
        global = {},
        char = {},
    }
end

-- 1. A fresh canonical database adopts the legacy profiles once.
do
    local raw = freshRaw()
    local legacy = {
        profiles = {
            Default = { enabled = false, levelUpSound = "custom_level" },
            ["Hardcore run"] = { enabled = true, lastSaved = 99, modules = { hardcore = true } },
        },
        activeProfile = "Hardcore run",
        global = { installedVersion = "v1.3.0" },
        char = { ["Bob - Realm"] = { reputationCache = { 1, 2 } } },
    }
    _G.BLUForeverDB = legacy
    local BLU = run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))

    assert(raw.activeProfile == "Hardcore run", "the legacy active profile becomes active")
    assert(raw.profiles["Hardcore run"].migratedFrom == "BLUForeverDB")
    assert(raw.profiles["Hardcore run"].migrationVersion == 1)
    assert(raw.migration.version == 1 and raw.migration.source == "BLUForeverDB")
    assert(raw.migration.at == 1234)
    assert(raw.profiles.Default.levelUpSound == "custom_level",
        "the generated Default profile is replaced by the legacy Default settings")
    assert(raw.profiles.Default.enabled == false)
    assert(raw.global.installedVersion == "v1.3.0", "global settings are adopted")
    assert(raw.char["Bob - Realm"].reputationCache[2] == 2, "character settings are adopted")
    assert(BLU.db.defaults and BLU.db.defaults.enabled == true, "shared defaults fill adopted profiles")
    assert(#BLU.printed == 1 and BLU.printed[1]:find("BLUForeverDB", 1, true),
        "adoption is announced once")
    assert(legacy.activeProfile == "Hardcore run" and legacy.profiles["Hardcore run"].migratedFrom == nil,
        "the legacy store is left untouched")

    raw.profiles["Hardcore run"].enabled = "changed"
    assert(legacy.profiles["Hardcore run"].enabled == true, "adopted tables are deep copies")
end

-- 1b. A legacy install with only the Default profile is still adopted.
do
    local raw = freshRaw()
    _G.BLUForeverDB = {
        profiles = { Default = { enabled = false, profession_skillup = "legacy_recipe" } },
        activeProfile = "Default",
    }
    local BLU = run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))
    assert(raw.migration.source == "BLUForeverDB")
    assert(raw.profiles.Default.profession_skillup == "legacy_recipe")
    assert(raw.profiles.Default.enabled == false)
    assert(#BLU.printed == 1)
end

-- 2. A canonical profile with saved user data is never replaced.
do
    local raw = freshRaw()
    raw.profiles.Default.lastSaved = 500
    raw.profiles.Default.levelUpSound = "retail_choice"
    _G.BLUForeverDB = {
        profiles = { ["Old run"] = { enabled = true } },
        activeProfile = "Old run",
    }
    local BLU = run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))

    assert(raw.profiles["Old run"] == nil, "legacy profiles do not overwrite a used database")
    assert(raw.profiles.Default.levelUpSound == "retail_choice")
    assert(raw.migration.skipped:find("already has user data", 1, true))
    assert(#BLU.printed == 0, "a skipped adoption is silent")
end

-- 3. Any additional canonical profile also counts as user data.
do
    local raw = freshRaw()
    raw.profiles["Retail main"] = { currentProfile = "Retail main" }
    _G.BLUForeverDB = { profiles = { Default = { enabled = false } }, activeProfile = "Default" }
    run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))
    assert(raw.profiles.Default.enabled == nil, "the protected Default profile is not replaced")
    assert(raw.migration.skipped ~= nil)
end

-- 4. No legacy global is a clean no-op and does not close the door.
do
    local raw = freshRaw()
    _G.BLUForeverDB = nil
    local BLU = run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))
    assert(raw.migration == nil, "an absent legacy file is not recorded as an adoption")
    assert(raw.profiles.Default.enabled == nil)
    assert(#BLU.printed == 0)
end

-- 4b. A target with no legacy global never writes migration state.
do
    local raw = freshRaw()
    local BLU = run(newBlu({ target = "retail", legacySavedVariables = {} }, raw))
    assert(raw.migration == nil)
    assert(#BLU.printed == 0)
end

-- 5. Re-running is idempotent even when the legacy global changes.
do
    local raw = freshRaw()
    _G.BLUForeverDB = { profiles = { ["First"] = { enabled = true } }, activeProfile = "First" }
    local BLU = newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw)
    run(BLU)
    local printedAfterFirst = #BLU.printed
    _G.BLUForeverDB = { profiles = { ["Second"] = { enabled = true } }, activeProfile = "Second" }
    run(BLU)
    assert(raw.profiles.Second == nil, "a second run does not adopt again")
    assert(#BLU.printed == printedAfterFirst, "a second run prints nothing")
end

-- 6. A catalog key map renames legacy keys without losing the value.
do
    local raw = freshRaw()
    _G.BLUClassicDB = {
        profiles = { ["Classic main"] = { classicMinimapIconEnabled = false, levelUpSound = "classic_level" } },
        activeProfile = "Classic main",
    }
    run(newBlu({
        target = "classic",
        legacySavedVariables = { "BLUClassicDB" },
        legacyKeyMap = { classicMinimapIconEnabled = "minimapIconEnabled" },
    }, raw))
    assert(raw.profiles["Classic main"].minimapIconEnabled == false)
    assert(raw.profiles["Classic main"].classicMinimapIconEnabled == nil)
    assert(raw.profiles["Classic main"].levelUpSound == "classic_level")
end

-- 7. Malformed legacy globals are ignored rather than raising.
do
    for _, value in ipairs({ "nope", 42, {}, { profiles = "bad" }, { profiles = {} } }) do
        local raw = freshRaw()
        _G.BLUForeverDB = value
        local BLU = run(newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, raw))
        assert(raw.migration == nil, "malformed legacy data is not adopted")
        assert(#BLU.printed == 0)
    end
end

-- 8. A missing canonical database leaves the legacy store alone.
do
    _G.BLUForeverDB = { profiles = { ["Old"] = { enabled = true } }, activeProfile = "Old" }
    local BLU = newBlu({ target = "forever", legacySavedVariables = { "BLUForeverDB" } }, nil)
    run(BLU)
    assert(_G.BLUForeverDB.profiles.Old.migratedFrom == nil)
end

-- 9. The actual Classic adapter preserves sound identity, volumes and None.
do
    _G.BLU = { Modules = {} }
    assert(loadfile("core/catalogs/classic.lua"))("BLU")
    local catalog = BLU.Catalog
    local path = "Interface\\AddOns\\BLU_Sounds\\chosen.ogg"
    local raw = freshRaw()
    local original = {
        LevelSoundSelect = 24, LevelVolume = 3,
        QuestSoundSelect = "custom:" .. path, QuestVolume = 1,
        CombatStartSoundSelect = 0, CombatStartVolume = 0,
        LootEpicSoundSelect = 37, LootEpicVolume = 2,
        modules = { honor = false },
        userCustomSounds = { { file = path } },
    }
    _G.BLUClassicDB = { profiles = { Default = original }, activeProfile = "Default" }
    run(newBlu(catalog, raw))
    local profile = raw.profiles.Default
    assert(profile.selectedSounds.levelup == "kingdom_hearts_3")
    assert(profile.soundVolumes.levelup == "high")
    assert(profile.selectedSounds.questturnin == catalog.customSoundID(path))
    assert(profile.soundVolumes.questturnin == "low")
    assert(profile.combat.selectedSounds.combat_start_sound == "None")
    assert(profile.combat.soundVolumes.combat_start_sound == "none")
    assert(profile.selectedSounds.lootopepic == "pokemon")
    assert(profile.soundVolumes.lootopepic == "medium")
    assert(catalog.defaultSounds.lootopepic and catalog.categoryModules.lootopepic == "loot")
    assert(catalog.moduleAliases.lootopepic == "loot")
    assert(catalog.profileDefaults.selectedSounds.lootopepic == "None")
    assert(profile.modules.honorrank == false)
    assert(original.QuestSoundSelect == "custom:" .. path and original.LootEpicSoundSelect == 37)
    assert(catalog.customSoundID(path) == catalog.customSoundID(path:gsub("\\", "/"):upper()),
        "path identity ignores separator/case differences")
    local missing = catalog.legacyProfileTransform({ QuestSoundSelect = "custom:missing.ogg" })
    assert(missing.selectedSounds.questturnin == catalog.customSoundID("missing.ogg"),
        "missing custom files remain explicitly unresolved, not silently replaced")
end

print("SETTINGS MIGRATION OK (one-way, idempotent, non-destructive, Classic schema)")
