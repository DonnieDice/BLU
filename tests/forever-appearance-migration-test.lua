local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end
local function newBlu(target, raw)
    _G.BLU = {
        Catalog = { target = target, legacySavedVariables = { "BLUForeverDB" } },
        Modules = {}, db = { _raw = raw },
        Print = function() end, PrintDebug = function() end,
    }
    assert(loadfile("core/systems/migration.lua"))("BLU")
    return BLU.Modules.migration
end
local original = {
    selectedSounds = { appearance = "custom:chosen", mount = "None", pet = "None", toy = "None" },
    soundVolumes = { appearance = "high" }, soundChannels = { appearance = "SFX" },
    modules = { loot = false, collectibles = true },
}
local raw = { profiles = { Default = copy(original), Alt = copy(original),
    Enabled = { modules = { loot = true, collectibles = true }, selectedSounds = { appearance = "None" } },
    Disabled = { modules = { loot = true, collectibles = false } } },
    migration = { version = 1 } }
local migration = newBlu("forever", raw)
migration:Init()
for _, name in ipairs({ "Default", "Alt" }) do
    local profile = raw.profiles[name]
    assert(profile.selectedSounds.appearance == "custom:chosen", "all profile sound choices survive")
    assert(profile.soundVolumes.appearance == "high" and profile.soundChannels.appearance == "SFX",
        "volume/channel survive without renaming their saved keys")
    assert(profile.modules.loot == false and profile.modules.collectibles == false,
        "moving Appearance cannot enable an old disabled Loot sound")
    assert(profile.bluCollectionsMigration == 1, "each profile records its own completed move")
end
assert(raw.profiles.Enabled.modules.collectibles and raw.profiles.Enabled.selectedSounds.appearance == "None")
assert(raw.profiles.Disabled.modules.collectibles == false, "do not enable already disabled Collections")
raw.profiles.Default.modules.collectibles = true
migration:Init()
assert(raw.profiles.Default.modules.collectibles, "idempotence: later Collections choices are not reset by Loot")
raw.profiles.Alt.modules.loot = true
migration:Init()
assert(raw.profiles.Alt.modules.collectibles == false, "later Loot changes no longer govern Appearance")

-- Old profiles imported/switched after startup can use the same upgrade.
local imported = copy(original)
migration:UpgradeCollectionsProfile(imported)
assert(imported.modules.collectibles == false and imported.selectedSounds.appearance == "custom:chosen")
migration:UpgradeCollectionsProfile(imported)
assert(imported.soundVolumes.appearance == "high")

-- The legacy source remains read-only; every adopted profile receives the move.
_G.BLUForeverDB = { activeProfile = "Other", profiles = { Default = copy(original), Other = copy(original) } }
local fresh = { profiles = { Default = {} } }
migration = newBlu("forever", fresh)
migration:Init()
assert(fresh.profiles.Other.modules.collectibles == false and fresh.activeProfile == "Other")
assert(fresh.profiles.Default.selectedSounds.appearance == "custom:chosen")
assert(BLUForeverDB.profiles.Other.modules.collectibles == true
    and BLUForeverDB.profiles.Other.bluCollectionsMigration == nil, "legacy store is never edited")

for _, target in ipairs({ "retail", "classic" }) do
    local other = { profiles = { Default = copy(original) }, migration = { version = 1 } }
    newBlu(target, other):Init()
    assert(other.profiles.Default.modules.collectibles == true
        and other.profiles.Default.bluCollectionsMigration == nil, target .. " remains untouched")
end

-- Run the real Forever registry against the upgraded disabled profile.
_G.BLU = { Modules = {}, db = raw.profiles.Alt, PrintDebug = function() end }
assert(loadfile("core/catalogs/forever.lua"))("BLU")
assert(loadfile("core/systems/registry.lua"))("BLU")
_G.GetTime = function() return 100 end
local registry = BLU.SoundRegistry
local plays = 0
registry.PlaySound = function() plays = plays + 1 return true end
assert(not registry:PlayCategorySound("appearance") and plays == 0, "migrated off state actually gates playback")
BLU.db.modules.collectibles = true
assert(registry:PlayCategorySound("appearance") and plays == 1, "Collections can later be explicitly enabled")
assert(BLU.db.selectedSounds.appearance == "custom:chosen", "the original selection was never discarded")
print("FOREVER APPEARANCE MIGRATION OK (all profiles, legacy adoption, idempotence, off state, playback)")
