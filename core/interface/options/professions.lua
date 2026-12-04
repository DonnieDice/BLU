--=====================================================================================
-- BLU - interface/options/professions.lua
-- Profession skill-up and recipe-learned sound options
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

function BLU.CreateProfessionPanel(panel)
	BLU:PrintDebug("[Options/Profession] Creating profession sound panel")
	local content = CreateFrame("Frame", nil, panel)
	content:SetPoint("TOPLEFT", 10, -10)
	content:SetPoint("BOTTOMRIGHT", -10, 10)

	local contentBg = content:CreateTexture(nil, "BACKGROUND")
	contentBg:SetAllPoints()
	contentBg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))

	if not BLU.db then
		local unavailable = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		unavailable:SetPoint("TOPLEFT", 0, -12)
		unavailable:SetText("|cffff6666Database not ready. Reopen this tab in a moment.|r")
		content:SetHeight(60)
		return
	end

	BLU.CreatePageHeader(content, {
		title = "Profession Sounds",
		icon = "Interface\\Icons\\Trade_Blacksmithing",
		module = "profession",
		description = "Skill-up and new recipe sounds",
	})

	if BLU.CreateSoundDropdown then
		local spacing = BLU.Modules.design.OptionsLayout
		local stride = spacing.soundRowHeight + spacing.gap
		BLU.CreateSoundDropdown(content, "profession_skillup", "Profession Skill-Up Sound", -56, nil)
		BLU.CreateSoundDropdown(content, "recipe_learned", "New Recipe Learned Sound", -56 - stride, nil)
	else
		BLU:PrintError("[Options/Profession] BLU.CreateSoundDropdown unavailable")
	end

	content:SetHeight(234)
end
