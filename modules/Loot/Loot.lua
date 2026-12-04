--=====================================================================================
-- BLU Loot Module
-- Forever uses the framework bag/recipe callbacks. Classic uses its own-loot
-- chat events and the locale-independent item-link quality colour.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local LootModule = { subscriptions = {}, lastPlayed = {} }

local LOOT_EVENT_ID = "loot_chat_item"
local MONEY_EVENT_ID = "loot_chat_money"
local PER_TRIGGER_COOLDOWN = 1.0

local QUALITY_BY_COLOR = {
    ff9d9d9d = 0, ffffffff = 1, ff1eff00 = 2,
    ff0070dd = 3, ffa335ee = 4, ffff8000 = 5,
}
local LOOT_TRIGGER_BY_QUALITY = {
    [2] = "lootuncommon", [3] = "lootrare",
    [4] = "lootopepic", [5] = "lootlegendary",
}

local function IsEnabled()
    if not BLU.db or BLU.db.enabled == false then return false end
    if BLU.db.modules and BLU.db.modules.loot == false then return false end
    return true
end

local function Play(category)
    if not IsEnabled() then return false end
    local now = GetTime and GetTime() or 0
    if (now - (LootModule.lastPlayed[category] or 0)) < PER_TRIGGER_COOLDOWN then return false end
    LootModule.lastPlayed[category] = now
    BLU:PlayCategorySound(category)
    return true
end

local function IsOwnLoot(guid, playerName)
    if guid and type(UnitGUID) == "function" then return guid == UnitGUID("player") end
    if playerName and type(UnitName) == "function" then
        local name = UnitName("player")
        return playerName == name or playerName:match("^([^%-]+)") == name
    end
    return false
end

function LootModule:OnChatLoot(event, text, playerName, _, _, _, _, _, _, _, _, _, guid)
    if type(text) ~= "string" or not IsOwnLoot(guid, playerName) then return false end
    local link = text:match("|c%x%x%x%x%x%x%x%x|Hitem:.-|h%[.-%]|h|r")
    local color = link and link:match("^|c(%x%x%x%x%x%x%x%x)")
    local quality = color and QUALITY_BY_COLOR[color:lower()]
    local category = quality and LOOT_TRIGGER_BY_QUALITY[quality]
    if category then return Play(category) end
    return false
end

function LootModule:OnMoney()
    return Play("lootcoin")
end

local function Subscribe(unsubscribe)
    if type(unsubscribe) == "function" then
        LootModule.subscriptions[#LootModule.subscriptions + 1] = unsubscribe
    end
end

local function InitClassicChatEvents(self)
    BLU:RegisterEvent("CHAT_MSG_LOOT", function(...) self:OnChatLoot(...) end, LOOT_EVENT_ID)
    BLU:RegisterEvent("CHAT_MSG_MONEY", function() self:OnMoney() end, MONEY_EVENT_ID)
    BLU:PrintDebug("[Loot] Classic item-quality and coin triggers initialized")
end

local function InitFrameworkLoot(self)
    local RGX = _G.RGXFramework
    local Loot = RGX and RGX.GetLoot and RGX:GetLoot()
    if not Loot then return end
    if Loot.OnItemLooted then
        Subscribe(Loot:OnItemLooted(function() Play("lootitem") end))
    end
    if Loot.OnRecipeLooted then
        Subscribe(Loot:OnRecipeLooted(function() Play("recipeloot") end))
    end
    BLU:PrintDebug("[Loot] Item and recipe loot triggers initialized")
end

function LootModule:Init()
    if self.initialized then return end
    self.initialized = true
    if BLU.Catalog and BLU.Catalog.lootChatEvents then
        InitClassicChatEvents(self)
    else
        InitFrameworkLoot(self)
    end
end

function LootModule:Cleanup()
    for i = #self.subscriptions, 1, -1 do pcall(self.subscriptions[i]) end
    self.subscriptions = {}
    BLU:UnregisterEvent("CHAT_MSG_LOOT", LOOT_EVENT_ID)
    BLU:UnregisterEvent("CHAT_MSG_MONEY", MONEY_EVENT_ID)
    self.lastPlayed = {}
    self.initialized = false
end

BLU.Modules = BLU.Modules or {}
BLU.Modules["loot"] = LootModule

if BLU.RegisterModule then BLU:RegisterModule(LootModule, "loot", "Loot Module") end

return LootModule
