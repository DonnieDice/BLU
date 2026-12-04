--=====================================================================================
-- BLU - interface/options/hardcore.lua
-- Hardcore panel: death sound triggers for yourself, party members, raid
-- members, and other players.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

function BLU.CreateHardcorePanel(panel)
	BLU:PrintDebug("[Options/Hardcore] Creating Hardcore panel")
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
		title = "Hardcore Sounds",
		icon = "Interface\\Icons\\Spell_Shadow_AnimateDead",
		module = "hardcore",
		description = "Death sounds for hardcore and self-found runs",
	})

	if BLU.CreateSoundDropdown then
		local spacing = BLU.Modules.design.OptionsLayout
		local stride = spacing.soundRowHeight + spacing.gap
		BLU.CreateSoundDropdown(content, "death_self", "Your death", -56, nil)
		BLU.CreateSoundDropdown(content, "death_party", "Party member death", -56 - stride, nil)
		BLU.CreateSoundDropdown(content, "death_raid", "Raid member death", -56 - 2 * stride, nil)
		BLU.CreateSoundDropdown(content, "death_other", "Other player death", -56 - 3 * stride, nil)
	else
		BLU:PrintError("[Options/Hardcore] BLU.CreateSoundDropdown unavailable")
	end

	content:SetHeight(458)
end
