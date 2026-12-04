--=====================================================================================
-- BLU Profession Module
-- Plays profile-selected sounds for profession skill and recipe gains.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local RGX = _G.RGXFramework
local Profession = RGX and type(RGX.GetProfession) == "function" and RGX:GetProfession() or nil
local ProfessionModule = { subscriptions = {} }

local function Subscribe(unsubscribe)
    if type(unsubscribe) == "function" then
        ProfessionModule.subscriptions[#ProfessionModule.subscriptions + 1] = unsubscribe
    end
end

local function PlayTrigger(eventType)
    if not BLU.db or BLU.db.enabled == false then return end
    if BLU.db.modules and BLU.db.modules.profession == false then return end
    if BLU.PlayCategorySound then BLU:PlayCategorySound(eventType) end
end

function ProfessionModule:Init()
    if not Profession then return false end
    if #self.subscriptions > 0 then return end

    Subscribe(Profession:OnSkillUp(function()
        PlayTrigger("profession_skillup")
    end))
    Subscribe(Profession:OnRecipeLearned(function()
        PlayTrigger("recipe_learned")
    end))

    BLU:PrintDebug("[Profession] Profession module initialized")
    if BLU.Emit then BLU:Emit("blu:moduleReady", "profession") end
end

function ProfessionModule:Cleanup()
    for index = #self.subscriptions, 1, -1 do
        pcall(self.subscriptions[index])
    end
    self.subscriptions = {}
    BLU:PrintDebug("[Profession] Profession module cleaned up")
end

BLU.Modules = BLU.Modules or {}
BLU.Modules["profession"] = ProfessionModule

return ProfessionModule
