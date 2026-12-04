--=====================================================================================
-- BLU Collectibles Module
-- Plays category sounds when a mount, pet, toy, or transmog appearance is acquired.
-- Sounds are selected per category (mount/pet/toy/transmog) in the options panel.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local CollectiblesModule = {}

local PER_TRIGGER_COOLDOWN = 1.0   -- seconds between same collectible type fires

local EVENT_ID_MOUNT = "collectibles_mount_added"
local EVENT_ID_PET = "collectibles_pet_added"
local EVENT_ID_TOY = "collectibles_toy_added"
local EVENT_ID_TRANSMOG = "collectibles_transmog_source_added"
local EVENT_ID_TRANSMOG_COSMETIC = "collectibles_transmog_cosmetic_source_added"

CollectiblesModule.lastSoundAt = {}

local function IsEnabled()
    if not BLU.db or BLU.db.enabled == false then return false end
    if BLU.db.modules and BLU.db.modules.collectibles == false then return false end
    return true
end

function CollectiblesModule:PlayCategoryTrigger(category)
    if not IsEnabled() then return false end

    local now = GetTime and GetTime() or 0
    local last = self.lastSoundAt[category] or 0
    if (now - last) < PER_TRIGGER_COOLDOWN then return false end
    self.lastSoundAt[category] = now

    BLU:PlayCategorySound(category)
    if BLU.db and BLU.db.debugMode then
        BLU:Print(BLU:Loc("DEBUG_COLLECTIBLE_ACQUIRED", category))
    end
    return true
end

function CollectiblesModule:OnMountAdded(event, mountID)
    return self:PlayCategoryTrigger("mount")
end

function CollectiblesModule:OnPetAdded(event, petID)
    return self:PlayCategoryTrigger("pet")
end

function CollectiblesModule:OnToyAdded(event, toyID)
    return self:PlayCategoryTrigger("toy")
end

local function AppearanceCategory()
    return (BLU.Catalog and BLU.Catalog.appearanceCategory) or "transmog"
end

function CollectiblesModule:OnTransmogSourceAdded(event, itemModifiedAppearanceID)
    return self:PlayCategoryTrigger(AppearanceCategory())
end

local DEFAULT_EVENT_SPECS = {
    { event = "NEW_MOUNT_ADDED", category = "mount", id = EVENT_ID_MOUNT },
    { event = "NEW_PET_ADDED", category = "pet", id = EVENT_ID_PET },
    { event = "NEW_TOY_ADDED", category = "toy", id = EVENT_ID_TOY },
    { event = "TRANSMOG_COLLECTION_SOURCE_ADDED", category = "transmog", id = EVENT_ID_TRANSMOG },
    { event = "TRANSMOG_COSMETIC_COLLECTION_SOURCE_ADDED", category = "transmog", id = EVENT_ID_TRANSMOG_COSMETIC },
}

local function EventSpecs()
    local catalogEvents = BLU.Catalog and BLU.Catalog.collectibleEvents
    if not catalogEvents then return DEFAULT_EVENT_SPECS end
    local specs = {}
    for _, category in ipairs({ "mount", "pet", "toy", "transmog" }) do
        local event = catalogEvents[category]
        if event then
            specs[#specs + 1] = {
                event = event,
                category = category,
                id = "collectibles_" .. category .. "_added",
            }
        end
    end
    return specs
end

function CollectiblesModule:GetSupportedCategories()
    local supported = {}
    local RGX = _G.RGXFramework
    for _, spec in ipairs(EventSpecs()) do
        local available = RGX and RGX.HasEvent and RGX:HasEvent(spec.event)
        if available or (not (BLU.Catalog and BLU.Catalog.target == "forever")
            and not (RGX and RGX.HasEvent)) then
            local category = spec.category == "transmog" and AppearanceCategory() or spec.category
            supported[category] = true
        end
    end
    return supported
end

function CollectiblesModule:Init()
    self.registeredEvents = {}
    local RGX = _G.RGXFramework
    local supported = self:GetSupportedCategories()
    for _, spec in ipairs(EventSpecs()) do
        local category = spec.category == "transmog" and AppearanceCategory() or spec.category
        if supported[category] and (not (RGX and RGX.HasEvent) or RGX:HasEvent(spec.event)) then
            BLU:RegisterEvent(spec.event, function(...)
                self:PlayCategoryTrigger(category)
            end, spec.id)
            self.registeredEvents[spec.event] = spec.id
        end
    end
    BLU:PrintDebug(BLU:Loc("MODULE_LOADED", "Collectibles"))
end

function CollectiblesModule:Cleanup()
    for event, id in pairs(self.registeredEvents or {}) do BLU:UnregisterEvent(event, id) end
    self.registeredEvents = {}
    if BLU.Catalog and BLU.Catalog.sections then self.lastSoundAt = {} end
    BLU:PrintDebug(BLU:Loc("MODULE_CLEANED_UP", "Collectibles"))
end

BLU.Modules = BLU.Modules or {}
BLU.Modules["collectibles"] = CollectiblesModule

if BLU.RegisterModule then
    BLU:RegisterModule(CollectiblesModule, "collectibles", "Collectibles Module")
end

return CollectiblesModule
