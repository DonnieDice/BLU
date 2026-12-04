-- Profession skill-up and recipe-learned consumer behavior plus shared-catalog wiring.
local function check(condition, message)
    if not condition then error("CHECK FAILED: " .. message, 2) end
end
local callbacks = {}
local function capture(name)
    return function(_, callback)
        callbacks[name] = callback
        return function() callbacks[name] = nil end
    end
end
local Profession = { OnSkillUp = capture("skill"), OnRecipeLearned = capture("recipe") }
_G.RGXFramework = { GetProfession = function() return Profession end }
local played = {}
_G.BLU = {
    db = { enabled = true, modules = { profession = true } },
    PrintDebug = function() end,
    Emit = function() end,
    PlayCategorySound = function(_, category) played[#played + 1] = category end,
}

local module = assert(loadfile("modules/Profession/Profession.lua"))("BLU")
module:Init()
check(type(callbacks.skill) == "function" and type(callbacks.recipe) == "function",
    "profession subscribes to both framework callbacks")
callbacks.skill("Alchemy", 28, 25, 150, 3)
callbacks.recipe(12345, 171, "Alchemy")
check(played[1] == "profession_skillup" and played[2] == "recipe_learned",
    "skill and recipe callbacks play their own categories")

BLU.db.modules.profession = false
callbacks.skill("Alchemy", 29, 28, 150, 1)
callbacks.recipe(55555, 171, "Alchemy")
check(#played == 2, "a disabled profession module plays nothing")
BLU.db.modules.profession = true
module:Cleanup()
check(callbacks.skill == nil and callbacks.recipe == nil, "cleanup unsubscribes both callbacks")
module:Init()
check(type(callbacks.skill) == "function" and type(callbacks.recipe) == "function",
    "profession resubscribes once after reinitialization")

_G.RGXFramework = {}
local legacy = assert(loadfile("modules/Profession/Profession.lua"))("BLU")
check(pcall(function() legacy:Init() end), "an older framework without GetProfession is tolerated")

local function read(path)
    local file = assert(io.open(path, "r")); local text = file:read("*a"); file:close(); return text
end
local config = read("core/systems/config.lua")
local catalog = read("core/catalogs/forever.lua")
local panel = read("core/interface/options/professions.lua")
local flavors = read("tools/consolidation/flavors.json")
for _, id in ipairs({ "profession_skillup", "recipe_learned" }) do
    check(catalog:find(id .. ' = "None"', 1, true), id .. " has a None selection default")
    check(catalog:find(id .. ' = "medium"', 1, true), id .. " has a volume default")
    check(catalog:find(id .. ' = "Master"', 1, true), id .. " has a channel default")
    check(catalog:find(id .. ' = "profession"', 1, true), id .. " has registry ownership")
end
check(catalog:find('profession_skillup = "profession"', 1, true)
    and catalog:find('recipe_learned = "profession"', 1, true),
    "the catalog owns both loader aliases")
check(catalog:find('"profession"', 1, true), "profession is in the Forever module inventory")
check(config:find("catalog.profileDefaults", 1, true),
    "the shared config merges flavor-owned defaults")
check(panel:find("Profession Skill-Up Sound", 1, true), "the page has a skill-up row")
check(panel:find("New Recipe Learned Sound", 1, true), "the page distinguishes learning from looting a recipe")
check(flavors:find('"modules/Profession/Profession.lua"', 1, true),
    "the flavor contract lists the profession module as a port input")
check(catalog:find("additionalMuteSoundIDs = { 73919 }", 1, true),
    "Forever declares Blizzard's verified new-recipe sound kit")

-- The existing default-sound owner mutes and restores the recipe toast together
-- with BLU's other defaults rather than introducing a second mute path.
local muted, unmuted = {}, {}
BLU.Catalog = { additionalMuteSoundIDs = { 73919 } }
BLU.RegisterEvent = function() end
_G.RGXFramework = {
    GetSound = function()
        return {
            MuteList = function(_, ids) for _, id in ipairs(ids) do muted[id] = true end end,
            UnmuteList = function(_, ids) for _, id in ipairs(ids) do unmuted[id] = true end end,
        }
    end,
}
assert(loadfile("core/sounds/sounds.lua"))("BLU")
BLU.Modules.sound_muter:MuteDefaultSounds()
check(muted[888] and muted[73919], "the recipe toast joins the existing default mute list")
BLU.Modules.sound_muter:UnmuteDefaultSounds()
check(unmuted[888] and unmuted[73919], "the recipe toast is restored by the existing unmute list")

print("PROFESSION TRIGGERS OK (skill, recipe, disable, cleanup, legacy tolerance, catalog wiring, default mute)")
