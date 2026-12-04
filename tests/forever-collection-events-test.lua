local callbacks, played = {}, {}
_G.GetTime = function() return 100 end
_G.RGXFramework = {
    HasEvent = function(_, event)
        return event == "NEW_MOUNT_ADDED" or event == "NEW_PET_ADDED"
            or event == "TRANSMOG_COLLECTION_SOURCE_ADDED"
    end,
}
_G.BLU = {
    Modules = {}, Catalog = { target = "forever", appearanceCategory = "appearance" },
    db = { enabled = true, modules = { collectibles = true } },
    PrintDebug = function() end, Print = function() end, Loc = function(_, key) return key end,
    RegisterEvent = function(_, event, fn, id) callbacks[event] = { fn = fn, id = id } end,
    UnregisterEvent = function(_, event) callbacks[event] = nil end,
    PlayCategorySound = function(_, category) played[#played + 1] = category end,
}
local module = assert(loadfile("modules/Collectibles/Collectibles.lua"))("BLU")
local supported = module:GetSupportedCategories()
assert(supported.mount and supported.pet and supported.appearance and not supported.toy,
    "unavailable client events do not expose dead collection categories")
module:Init()
assert(#played == 0, "Init never scans/replays the existing collection")
assert(callbacks.NEW_MOUNT_ADDED and callbacks.NEW_PET_ADDED and not callbacks.NEW_TOY_ADDED,
    "subscriptions match available rows")
assert(not callbacks.PLAYER_LOGIN and not callbacks.PLAYER_ENTERING_WORLD, "no login/reload collection playback")
callbacks.NEW_MOUNT_ADDED.fn("NEW_MOUNT_ADDED", 1)
assert(#played == 1 and played[1] == "mount")
module:Cleanup()
module:Init()
assert(#played == 1, "cleanup/re-init never emits existing acquisition sounds")
RGXFramework.HasEvent = nil
supported = module:GetSupportedCategories()
assert(not next(supported), "unknown Forever event availability is not fabricated support")
local file = assert(io.open("core/interface/options/sound_panel.lua", "rb"))
local source = file:read("*a") file:close()
assert(source:find("if supported[row.triggerId]", 1, true), "UI uses the same availability gate as subscriptions")
local pet = assert(source:find('{ label = "Pet Learned Sound", triggerId = "pet" }', 1, true))
local toy = assert(source:find('{ label = "Toy Learned Sound", triggerId = "toy" }', 1, true))
assert(pet < toy, "Forever Collections order is Appearance, Mount, Pet, Toy")
print("FOREVER COLLECTION EVENTS OK (availability, subscriptions, no login/reload replay, row order)")
