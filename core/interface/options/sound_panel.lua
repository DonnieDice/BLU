--=====================================================================================
-- BLU - interface/options/sound_panel.lua
-- Sound selection panel for events
--=====================================================================================

local addonName = ...
local ADDON_PATH = "Interface\\AddOns\\" .. addonName .. "\\"
local BLU = _G["BLU"]

local SoundPanel = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["sound_panel"] = SoundPanel

local EVENT_MODULE_MAP = {
	loot = "loot",
	honorrank = "honor",
	honorgain = "honor",
	pvpvictory = "honor",
	lootitem = "loot",
	recipeloot = "loot",
	appearance = "collectibles",
	renownrank = "renown",
	delvecompanion = "delve",
	questaccept = "quest",
	questturnin = "quest",
	questprogress = "quest",
	achievementprogress = "achievement",
	petcapture = "battlepet",
	delvelifelost = "delve",
	delvelifegained = "delve",
	housingxpgained = "housing",
	housingleveledup = "housing",
	housingrewardsreceived = "housing",
	housingdecorcollected = "housing",
	transmog = "collectibles",
	profession_skillup = "profession",
	recipe_learned = "profession",
}
if BLU.Catalog and BLU.Catalog.sections then EVENT_MODULE_MAP = BLU.Catalog.panelModules end

local function CreateSoundDropdown(parent, eventType, label, yOffset, soundType, listEventType)
	local actualEventType = soundType or eventType
	BLU:PrintDebug("[Options/SoundPanel] Creating sound dropdown for '" .. tostring(actualEventType) .. "'")

	local container = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	container:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOffset)
	container:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, yOffset)
	container:SetHeight(68)
	BLU.Modules.design:ApplyBackdrop(container, "Solid", {0.08, 0.11, 0.15, 0.92}, {0.14, 0.20, 0.28, 1})

	local dropdownLabel = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	dropdownLabel:SetPoint("TOPLEFT", 10, -6)
	dropdownLabel:SetPoint("TOPRIGHT", container, "TOPRIGHT", -10, -6)
	dropdownLabel:SetJustifyH("LEFT")
	dropdownLabel:SetTextColor(BLU.TextColor("primary"))
	dropdownLabel:SetText(label)

	local function getVolume()
		return (BLU.db and BLU.db.soundVolumes and BLU.db.soundVolumes[actualEventType]) or "medium"
	end

	local function setVolume(volume)
		if not BLU.db then return end
		BLU.db.soundVolumes = BLU.db.soundVolumes or {}
		BLU.db.soundVolumes[actualEventType] = volume
		BLU:PrintDebug("[Options/SoundPanel] Set volume for '" .. tostring(actualEventType) .. "' to '" .. tostring(volume) .. "'")
	end

	local volumeControl = CreateFrame("Frame", nil, container)
	volumeControl:SetHeight(18)

	local volButton = CreateFrame("Button", nil, volumeControl)
	volButton:SetAllPoints(volumeControl)
	volButton:SetHeight(18)

	local volLabel = volumeControl:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	volLabel:SetTextColor(BLU.Color("text", 0.70, 0.78, 0.86))
	volLabel:SetPoint("TOP", volButton, "BOTTOM", 0, 2)
	volLabel:Hide()

	volButton:SetScript("OnEnter", function() volLabel:Show() end)
	volButton:SetScript("OnLeave", function() volLabel:Hide() end)

	local volTrack = volumeControl:CreateTexture(nil, "ARTWORK")
	volTrack:SetHeight(4)
	volTrack:SetPoint("LEFT", volButton, "LEFT", 0, 0)
	volTrack:SetPoint("RIGHT", volButton, "RIGHT", 0, 0)
	volTrack:SetPoint("CENTER", volButton, "CENTER", 0, 0)
	volTrack:SetColorTexture(BLU.Color("fill", 0.14, 0.20, 0.28, 1))

	local volFill = volumeControl:CreateTexture(nil, "ARTWORK")
	volFill:SetHeight(4)
	volFill:SetPoint("LEFT", volTrack, "LEFT", 0, 0)
	volFill:SetColorTexture(unpack(BLU.Modules.design.Colors.Primary))

	local volThumb = volumeControl:CreateTexture(nil, "ARTWORK")
	volThumb:SetSize(8, 8)
	volThumb:SetTexture("Interface\\Buttons\\WHITE8x8")
	volThumb:SetVertexColor(1, 1, 1, 1)

	-- The fill and thumb are placed in pixels, so they must be recomputed from the
	-- control's CURRENT width. Doing it once at apply time left them at a stale
	-- spot whenever the row was laid out or resized afterwards (tab first shown,
	-- window rescaled, selection changing the row width).
	local currentVolume = "medium"

	local function updateVisuals()
		local trackWidth = volButton:GetWidth() or 0
		if trackWidth < 1 then return false end
		local pct = 0.50
		if currentVolume == "low" then
			pct = 0.15
		elseif currentVolume == "high" then
			pct = 0.85
		end
		local fillW = math.max(4, trackWidth * pct)
		volFill:SetWidth(fillW)
		volThumb:ClearAllPoints()
		volThumb:SetPoint("CENTER", volTrack, "LEFT", fillW, 0)
		volLabel:SetText((currentVolume:gsub("^%l", string.upper)))
		return true
	end

	local function applyVolume(volume)
		if volume ~= "low" and volume ~= "high" then
			volume = "medium"
		end
		currentVolume = volume
		setVolume(volume)

		if not updateVisuals() then
			volumeControl:SetScript("OnUpdate", function()
				if updateVisuals() then
					volumeControl:SetScript("OnUpdate", nil)
				end
			end)
		end
	end

	volButton:SetScript("OnSizeChanged", function() updateVisuals() end)
	volumeControl:HookScript("OnShow", function()
		currentVolume = getVolume()
		updateVisuals()
	end)

	volButton:SetScript("OnMouseDown", function(self)
		local cursorX = GetCursorPosition()
		local scale = self:GetEffectiveScale()
		local left = self:GetLeft() and (self:GetLeft() * scale) or 0
		local width = math.max(1, (self:GetWidth() or 1) * scale)
		local percent = math.max(0, math.min(1, (cursorX - left) / width))
		if percent < 0.34 then
			applyVolume("low")
		elseif percent > 0.66 then
			applyVolume("high")
		else
			applyVolume("medium")
		end
	end)

	volButton:SetScript("OnMouseWheel", function()
		local current = getVolume()
		if current == "low" then
			applyVolume("medium")
		elseif current == "medium" then
			applyVolume("high")
		else
			applyVolume("low")
		end
	end)
	volButton:EnableMouseWheel(true)

	-- Real initial show/position/restore happens once via LayoutControls(),
	-- called after real anchors exist (see the bottom of this function).
	-- An early applyVolume() here would run before volumeControl has any
	-- SetPoint, then get hidden immediately, so its OnUpdate retry can never
	-- tick — dead work.
	volumeControl:Hide()

	local function isBluVolumeSelection(selectionValue)
		if selectionValue == "random" then
			return false -- random always plays at medium; no volume slider needed
		end
		if selectionValue == "None" then
			return false
		end
		if not selectionValue or selectionValue == "default" then
			return true
		end
		if type(selectionValue) ~= "string" or selectionValue:match("^external:") then
			return false
		end
		if not (BLU.SoundRegistry and BLU.SoundRegistry.GetSound) then
			return false
		end
		local soundInfo = BLU.SoundRegistry:GetSound(selectionValue)
		if not soundInfo then
			return false
		end
		return soundInfo.hasVolumeVariants == true
	end

	local function updateSoundControlMode(selectionValue)
		local showVolume = isBluVolumeSelection(selectionValue)

		if showVolume then
			applyVolume(getVolume())
			volumeControl:Show()
		else
			volumeControl:Hide()
		end

		return showVolume
	end

	local testBtn = BLU.Modules.design:CreateButton(container, "Test", 60, 22)
	testBtn:SetScript("OnClick", function(self)
		BLU:PrintDebug("Test button clicked for event: " .. actualEventType)
		local selectedSound = BLU.db and BLU.db.selectedSounds and BLU.db.selectedSounds[actualEventType]
		BLU:PrintDebug("Selected sound is: " .. tostring(selectedSound))

		if selectedSound and selectedSound ~= "default" and selectedSound ~= "None"
			and BLU.SoundRegistry and BLU.SoundRegistry.PreviewSound then
			BLU.SoundRegistry:PreviewSound(selectedSound, {
				categoryOverride = actualEventType,
				previewKey = "event:" .. tostring(actualEventType),
			})
		elseif BLU.PlayCategorySound then
			BLU:PlayCategorySound(actualEventType)
		elseif BLU.Modules.registry and BLU.Modules.registry.PlayCategorySound then
			BLU.Modules.registry:PlayCategorySound(actualEventType)
		end
	end)

	local function RefreshTestButtonState()
		local selectedSound = BLU.db and BLU.db.selectedSounds and BLU.db.selectedSounds[actualEventType]
		local isPlaying = selectedSound
			and selectedSound ~= "default"
			and selectedSound ~= "None"
			and BLU.SoundRegistry
			and BLU.SoundRegistry.IsPreviewPlaying
			and BLU.SoundRegistry:IsPreviewPlaying(selectedSound, "event:" .. tostring(actualEventType))
		testBtn:SetText(isPlaying and "Stop" or "Test")
	end

	if BLU.SoundRegistry and BLU.SoundRegistry.RegisterPreviewListener then
		BLU.SoundRegistry:RegisterPreviewListener(function()
			if testBtn and testBtn:IsVisible() then
				RefreshTestButtonState()
			end
		end)
	end

	local dropdown = CreateFrame("Frame", "BLUDropdown_" .. actualEventType, container, "UIDropDownMenuTemplate")
	dropdown:SetPoint("TOPLEFT", dropdownLabel, "BOTTOMLEFT", -16, -8)
	UIDropDownMenu_SetWidth(dropdown, 220)
	dropdown:SetAlpha(0)
	dropdown:SetScale(0.01)

	local dropdownButton = CreateFrame("Button", nil, container, "BackdropTemplate")
	dropdownButton:SetPoint("TOPLEFT", dropdownLabel, "BOTTOMLEFT", 0, -8)
	dropdownButton:SetHeight(22)
	dropdownButton:SetWidth(220)
	dropdownButton:SetBackdrop(BLU.Modules.design.Backdrops.Button)
	dropdownButton:SetBackdropColor(BLU.Color("fill", 0.10, 0.14, 0.19, 0.96))
	dropdownButton:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
	dropdownButton:RegisterForClicks("LeftButtonUp")

	local dropdownButtonLabel = dropdownButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	dropdownButtonLabel:SetPoint("LEFT", 8, 0)
	dropdownButtonLabel:SetPoint("RIGHT", -18, 0)
	dropdownButtonLabel:SetJustifyH("LEFT")
	dropdownButtonLabel:SetWordWrap(false)
	dropdownButtonLabel:SetMaxLines(1)
	dropdownButtonLabel:SetTextColor(BLU.Color("text", 0.84, 0.84, 0.84, 1))

	local dropdownArrow = dropdownButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	dropdownArrow:SetPoint("RIGHT", -6, 0)
	dropdownArrow:SetText("v")
	dropdownArrow:SetTextColor(BLU.Color("text", 0.70, 0.78, 0.86, 1))

	dropdownButton:SetScript("OnClick", function(self)
		ToggleDropDownMenu(1, nil, dropdown, self, 0, 0)
	end)
	dropdownButton:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
	end)
	dropdownButton:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
	end)

	local function LayoutControls(showVolume)
		dropdownButton:ClearAllPoints()
		volumeControl:ClearAllPoints()
		testBtn:ClearAllPoints()

		dropdownButton:SetPoint("LEFT", container, "LEFT", 10, 0)
		dropdownButton:SetPoint("TOP", dropdownLabel, "BOTTOM", 0, -8)
		local availableWidth = container:GetWidth() or 300
		local dropdownWidth = BLU.Modules.design:GetSoundSelectorWidth(availableWidth)
		dropdownButton:SetWidth(dropdownWidth)

		testBtn:SetPoint("RIGHT", container, "RIGHT", -10, 0)
		testBtn:SetPoint("TOP", dropdownLabel, "BOTTOM", 0, -8)

		if showVolume then
			volumeControl:SetPoint("TOP", dropdownButton, "TOP", 0, -2)
			volumeControl:SetPoint("LEFT", dropdownButton, "RIGHT", 12, 0)
			volumeControl:SetPoint("RIGHT", testBtn, "LEFT", -12, 0)
			volumeControl:Show()
			applyVolume(getVolume())
		else
			volumeControl:Hide()
		end

		UIDropDownMenu_SetWidth(dropdown, dropdownWidth)
	end

	-- Per-faction hosts acquire their width after the selector is constructed.
	-- Reflow against the live width instead of retaining the 80px minimum.
	local function RefreshControlLayout()
		local selected = BLU.db and BLU.db.selectedSounds
			and BLU.db.selectedSounds[actualEventType] or "default"
		LayoutControls(updateSoundControlMode(selected))
	end
	container:HookScript("OnSizeChanged", RefreshControlLayout)
	container:HookScript("OnShow", RefreshControlLayout)

	dropdown.currentButtonLabel = dropdownButtonLabel
	dropdown.eventId = actualEventType
	dropdown.eventListId = listEventType

	UIDropDownMenu_Initialize(dropdown, function(self, level, menuList)
		local MAX_SOUNDS_PER_MENU_PAGE = 24
		local MENU_LIST_MIN_WIDTH = 140
		local MENU_LIST_MAX_WIDTH = 460
		local MENU_TEXT_PADDING = 42
		local MENU_ARROW_PADDING = 18
		local MENU_PREVIEW_PADDING = 42
		local MENU_RIGHT_PADDING = 8
		level = level or 1

		if not BLU.db then return end
		BLU.db.selectedSounds = BLU.db.selectedSounds or {}

		local RGX = _G.RGXFramework
		local Drops = RGX:GetDropdowns()

		local function getDropDownListFrame(levelToUse)
			return Drops:GetListFrame(levelToUse)
		end

		local function shortenLabel(text, maxChars)
			return Drops:ShortenLabel(text, maxChars)
		end

		local function trimSoundNameForSubmenu(soundName, parentLabel)
			if type(soundName) ~= "string" then
				return ""
			end

			if type(parentLabel) ~= "string" or parentLabel == "" then
				return soundName
			end

			local escapedParent = string.gsub(parentLabel, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
			local withoutDashPrefix = string.gsub(soundName, "^" .. escapedParent .. "%s*%-%s*", "")
			if withoutDashPrefix ~= soundName then
				return withoutDashPrefix
			end

			local withoutColonPrefix = string.gsub(soundName, "^" .. escapedParent .. "%s*:%s*", "")
			if withoutColonPrefix ~= soundName then
				return withoutColonPrefix
			end

			return soundName
		end

		-- Keep level 1 aligned with the parent dropdown, but let nested menus
		-- size closer to their actual content width.
		local BASE_MIN_WIDTH = math.floor(dropdown:GetWidth())
		if BASE_MIN_WIDTH < 100 then BASE_MIN_WIDTH = 260 end

		local function getMinWidthForLevel(levelToUse)
			if (levelToUse or 1) <= 1 then
				return BASE_MIN_WIDTH
			end

			return math.max(150, math.floor(BASE_MIN_WIDTH * 0.58))
		end

		local function getLeftInsetForLevel(levelToUse)
			if (levelToUse or 1) == 1 then
				return 24
			end

			if (levelToUse or 1) >= 3 then
				return 24
			end

			return 10
		end

		local function shouldCompactRightControl(levelToUse)
			return (levelToUse or 1) < 3
		end

		local function forceListFrameWidth(levelToUse)
			Drops:ForceWidth(levelToUse, getMinWidthForLevel(levelToUse), getLeftInsetForLevel(levelToUse), {
				countKey = "bluCountLabel",
				inlineKeys = {"bluPreviewButton"},
				skin = BLU.Modules.design.ListSkin,
				compactRight = shouldCompactRightControl(levelToUse),
			})
		end

		local function resetDropDownListFrame(levelToUse)
			Drops:HideInlineButtons(levelToUse, "bluPreviewButton")
			Drops:HideInlineButtons(levelToUse, "bluDeleteButton")
		end

		local function hideInlinePreviewButtons(levelToUse)
			local listFrame = getDropDownListFrame(levelToUse)
			if not listFrame then
				return
			end

			local maxButtons = UIDROPDOWNMENU_MAXBUTTONS or 32
			for i = 1, maxButtons do
				local button = _G[listFrame:GetName() .. "Button" .. i]
				if button then
					if button.bluPreviewButton then
						button.bluPreviewButton:Hide()
					end
					if button.bluDeleteButton then
						button.bluDeleteButton:Hide()
					end
					if button.bluCountLabel then
						button.bluCountLabel:Hide()
					end
				end
			end
		end

		local function attachInlinePreviewButton(levelToUse, soundId)
			local listFrame = getDropDownListFrame(levelToUse)
			if not listFrame or not listFrame.numButtons then
				return
			end

			local button = _G[listFrame:GetName() .. "Button" .. listFrame.numButtons]
			if not button then
				return
			end

			local previewButton = button.bluPreviewButton
			if not previewButton then
				previewButton = CreateFrame("Button", nil, button, "BackdropTemplate")
				previewButton:SetSize(34, 16)
				previewButton:SetBackdrop(BLU.Modules.design.Backdrops.Button)
				previewButton:SetBackdropColor(BLU.Color("fill", 0.08, 0.10, 0.13, 0.95))
				previewButton:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
				previewButton:RegisterForClicks("LeftButtonUp")
				previewButton:SetScript("OnClick", function(btn)
					if btn.soundId and BLU.SoundRegistry and BLU.SoundRegistry.PreviewSound then
						BLU.SoundRegistry:PreviewSound(btn.soundId, {
							categoryOverride = actualEventType,
							previewKey = btn.previewKey,
						})
						-- Read the button's own label state back from the single
						-- authoritative source (IsPreviewPlaying) rather than the
						-- PreviewSound return tuple, matching every other place in
						-- this file that displays Play/Stop state. This is what
						-- made the label lag a click behind actual playback.
						if btn.label and BLU.SoundRegistry.IsPreviewPlaying then
							local isPlaying = BLU.SoundRegistry:IsPreviewPlaying(btn.soundId, btn.previewKey)
							btn.label:SetText(isPlaying and "Stop" or "Play")
						end
						if dropdown._refreshInlinePreviewButtons then
							dropdown:_refreshInlinePreviewButtons()
						end
						if _G.RGXFramework and _G.RGXFramework.After then
							_G.RGXFramework:After(0, function()
								if dropdown and dropdown._refreshInlinePreviewButtons then
									dropdown:_refreshInlinePreviewButtons()
								end
							end)
						end
					end
				end)
				previewButton:SetScript("OnEnter", function(btn)
					btn:SetBackdropColor(BLU.Color("fill", 0.12, 0.16, 0.22, 1))
					btn:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
					GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
					local isPlaying = BLU.SoundRegistry
						and BLU.SoundRegistry.IsPreviewPlaying
						and BLU.SoundRegistry:IsPreviewPlaying(btn.soundId, btn.previewKey)
					GameTooltip:SetText(isPlaying and "Stop" or "Play")
					GameTooltip:AddLine(isPlaying and "Click to stop this preview." or "Click to play this sound.", 0.7, 0.7, 0.7, true)
					GameTooltip:Show()
				end)
				previewButton:SetScript("OnLeave", function(btn)
					btn:SetBackdropColor(BLU.Color("fill", 0.08, 0.10, 0.13, 0.95))
					btn:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
					GameTooltip:Hide()
				end)

				local label = previewButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				label:SetPoint("CENTER", 0, 0)
				label:SetText("Play")
				label:SetTextColor(unpack(BLU.Modules.design.Colors.Primary))
				previewButton.label = label
				button.bluPreviewButton = previewButton
			end

			previewButton.previewKey = "soundpanel:inline:" .. tostring(actualEventType) .. ":" .. tostring(soundId)
			previewButton.soundId = soundId
			if previewButton.label and BLU.SoundRegistry and BLU.SoundRegistry.IsPreviewPlaying and BLU.SoundRegistry:IsPreviewPlaying(soundId, previewButton.previewKey) then
				previewButton.label:SetText("Stop")
			elseif previewButton.label then
				previewButton.label:SetText("Play")
			end
			previewButton:Show()

			local normalText = _G[button:GetName() .. "NormalText"]
			previewButton:ClearAllPoints()
			previewButton:SetPoint("RIGHT", button, "RIGHT", -8, 0)

			if normalText then
				normalText:ClearAllPoints()
				normalText:SetPoint("LEFT", button, "LEFT", 10, 0)
				normalText:SetPoint("RIGHT", previewButton, "LEFT", -6, 0)
				normalText:SetJustifyH("LEFT")
			end
		end

		local function refreshVisibleInlinePreviewButtons()
			local maxLevels = UIDROPDOWNMENU_MAXLEVELS or 3
			local maxButtons = UIDROPDOWNMENU_MAXBUTTONS or 32
			for levelToUse = 1, maxLevels do
				local listFrame = getDropDownListFrame(levelToUse)
				if listFrame then
					for index = 1, maxButtons do
						local button = _G[listFrame:GetName() .. "Button" .. index]
						local previewButton = button and button.bluPreviewButton
						if previewButton and previewButton.label then
							local isPlaying = BLU.SoundRegistry
								and BLU.SoundRegistry.IsPreviewPlaying
								and BLU.SoundRegistry:IsPreviewPlaying(previewButton.soundId, previewButton.previewKey)
							previewButton.label:SetText(isPlaying and "Stop" or "Play")
						end
					end
				end
			end
		end

		dropdown._refreshInlinePreviewButtons = refreshVisibleInlinePreviewButtons

		local function attachInlineCountLabel(levelToUse, text)
			local listFrame = getDropDownListFrame(levelToUse)
			if not listFrame or not listFrame.numButtons then
				return
			end

			local button = _G[listFrame:GetName() .. "Button" .. listFrame.numButtons]
			if not button then
				return
			end

			local countLabel = button.bluCountLabel
			if not countLabel then
				countLabel = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				countLabel:SetJustifyH("RIGHT")
				countLabel:SetTextColor(BLU.Color("text", 0.72, 0.72, 0.72))
				button.bluCountLabel = countLabel
			end

			countLabel:SetText(text or "")
			countLabel:Show()
		end

		resetDropDownListFrame(level)
		hideInlinePreviewButtons(level)
		refreshVisibleInlinePreviewButtons()

		local function hasEntries(groupData)
			if type(groupData) ~= "table" then
				return false
			end

			if #groupData > 0 then
				return true
			end

			for _, value in pairs(groupData) do
				if type(value) == "table" and #value > 0 then
					return true
				end
			end

			return false
		end

		local function formatTopLevelGroupLabel(groupKey, count)
			local text = tostring(groupKey or "")
			if groupKey == "BLU Other Game Sounds" or groupKey == "Shared Media" then
				text = "|cffffff00" .. text .. "|r"
			end

			return text .. " (" .. tostring(count or 0) .. ")"
		end

		local function onSoundSelected(value, text)
			BLU.db.selectedSounds[self.eventId] = value
			UIDropDownMenu_SetText(self, text)
			if self.currentButtonLabel then
				self.currentButtonLabel:SetText(text)
			end
			LayoutControls(updateSoundControlMode(value))
			BLU:PrintDebug("[Options/SoundPanel] Selected sound '" .. tostring(value) .. "' for '" .. tostring(self.eventId) .. "'")
			CloseDropDownMenus()
		end

		local function addSoundSelectEntry(levelToUse, soundId, soundName, parentLabel)
			local trimmedSoundName = trimSoundNameForSubmenu(soundName, parentLabel)
			local maxChars = 46
			if levelToUse >= 3 then
				maxChars = 120
			elseif levelToUse >= 2 then
				maxChars = 60
			end
			local displayText, wasTruncated = shortenLabel(trimmedSoundName, maxChars)
			local selectInfo = UIDropDownMenu_CreateInfo()
			selectInfo.text = displayText
			selectInfo.value = soundId
			selectInfo.func = function()
				onSoundSelected(soundId, trimmedSoundName)
			end
			selectInfo.checked = BLU.db.selectedSounds[dropdown.eventId] == soundId
			if wasTruncated or trimmedSoundName ~= soundName then
				selectInfo.tooltipTitle = soundName
			end
			UIDropDownMenu_AddButton(selectInfo, levelToUse)
			attachInlinePreviewButton(levelToUse, soundId)
		end

		local function renderPagedSoundList(levelToUse, sounds, page, parentLabel)
			table.sort(sounds, function(a, b) return a.name < b.name end)

			local totalSounds = #sounds
			local totalPages = math.max(1, math.ceil(totalSounds / MAX_SOUNDS_PER_MENU_PAGE))
			local safePage = math.max(1, math.min(page or 1, totalPages))
			local startIndex = ((safePage - 1) * MAX_SOUNDS_PER_MENU_PAGE) + 1
			local endIndex = math.min(totalSounds, startIndex + MAX_SOUNDS_PER_MENU_PAGE - 1)

			if totalPages > 1 then
				local pageInfo = UIDropDownMenu_CreateInfo()
				pageInfo.text = string.format("|cff7fd0ffPage %d/%d|r", safePage, totalPages)
				pageInfo.isTitle = true
				pageInfo.notCheckable = true
				UIDropDownMenu_AddButton(pageInfo, levelToUse)
			end

			for i = startIndex, endIndex do
				local sound = sounds[i]
				addSoundSelectEntry(levelToUse, sound.id, sound.name, parentLabel)
			end
		end
		local customHierarchy = {
			["BLU WoW Defaults"] = {},
			["BLU Other Game Sounds"] = {},
			["User Custom Sounds"] = {},
			["Shared Media"] = {},
		}
		if BLU.SoundRegistry and BLU.SoundRegistry.GetSoundsGroupedForUI then
			customHierarchy = BLU.SoundRegistry:GetSoundsGroupedForUI(self.eventListId or self.eventId) or customHierarchy
		end

		if level == 1 then
			local specialOptions = {
				{text = "|cffff4444None|r", value = "None"},
				{text = "|cff00ff00Random|r", value = "random"},
				{text = "Default Sound", value = "default"},
			}
			for _, info in ipairs(specialOptions) do
				local dInfo = UIDropDownMenu_CreateInfo()
				dInfo.text = info.text
				dInfo.value = info.value
				dInfo.func = function() onSoundSelected(info.value, info.text) end
				dInfo.checked = BLU.db.selectedSounds[self.eventId] == info.value
				UIDropDownMenu_AddButton(dInfo, level)
			end

			local sep = UIDropDownMenu_CreateInfo()
			sep.notClickable = true
			sep.notCheckable = true
			UIDropDownMenu_AddButton(sep, level)

			local sortedTopLevelKeys = {"BLU WoW Defaults", "BLU Other Game Sounds", "User Custom Sounds", "Shared Media"}

			for _, groupKey in ipairs(sortedTopLevelKeys) do
				if hasEntries(customHierarchy[groupKey]) then
					local count = 0
					if groupKey == "BLU WoW Defaults" then
						count = #customHierarchy[groupKey]
						-- Avoid duplicating "Default Sound" with a one-item defaults submenu.
						if count <= 1 then
							count = 0
						end
					elseif groupKey == "User Custom Sounds" then
						count = #customHierarchy[groupKey]
					else
						for _, packSounds in pairs(customHierarchy[groupKey]) do
							count = count + #packSounds
						end
					end

					if count > 0 then
						local info = UIDropDownMenu_CreateInfo()
						info.text = formatTopLevelGroupLabel(groupKey, count)
						info.value = groupKey
						info.hasArrow = true
						info.menuList = groupKey
						info.notCheckable = true
						UIDropDownMenu_AddButton(info, level)
					end
				end
			end
		elseif level == 2 then
			local groupKey = menuList
			local subgroups = customHierarchy[groupKey]
			if type(subgroups) ~= "table" then
				return
			end

			if groupKey == "BLU WoW Defaults" or groupKey == "User Custom Sounds" then
				table.sort(subgroups, function(a, b) return a.name < b.name end)
				for _, sound in ipairs(subgroups) do
					addSoundSelectEntry(level, sound.id, sound.name)
				end
			else
				local sortedSubKeys = {}
				for subKey in pairs(subgroups) do
					table.insert(sortedSubKeys, subKey)
				end
				table.sort(sortedSubKeys)

				for _, subKey in ipairs(sortedSubKeys) do
					local sounds = subgroups[subKey]
					local pageCount = math.max(1, math.ceil(#sounds / MAX_SOUNDS_PER_MENU_PAGE))
					local displaySubKey, subKeyTruncated = shortenLabel(subKey, 60)
					local info = UIDropDownMenu_CreateInfo()
					info.value = subKey
					info.notCheckable = true
					info.hasArrow = true
					if pageCount > 1 then
						info.menuList = {group = groupKey, sub = subKey, type = "pack_pages", pageCount = pageCount}
					else
						info.menuList = {group = groupKey, sub = subKey, type = "pack", page = 1}
					end
					info.text = displaySubKey
					if subKeyTruncated then
						info.tooltipTitle = subKey
					end
					UIDropDownMenu_AddButton(info, level)
					attachInlineCountLabel(level, "(" .. #sounds .. ")")
				end
			end
		elseif level == 3 then
			if type(menuList) ~= "table" then
				return
			end

			local groupKey = menuList.group
			local subKey = menuList.sub
			local groupData = customHierarchy[groupKey]
			local soundsToDisplay = groupData and groupData[subKey]

			if type(soundsToDisplay) == "table" then
				if menuList.type == "pack_pages" then
					table.sort(soundsToDisplay, function(a, b) return a.name < b.name end)
					local pageCount = math.max(1, math.ceil(#soundsToDisplay / MAX_SOUNDS_PER_MENU_PAGE))
					for pageIndex = 1, pageCount do
						local firstEntry = ((pageIndex - 1) * MAX_SOUNDS_PER_MENU_PAGE) + 1
						local lastEntry = math.min(#soundsToDisplay, firstEntry + MAX_SOUNDS_PER_MENU_PAGE - 1)
						local pageInfo = UIDropDownMenu_CreateInfo()
						pageInfo.notCheckable = true
						pageInfo.hasArrow = true
						pageInfo.menuList = {group = groupKey, sub = subKey, type = "pack", page = pageIndex}
						pageInfo.text = string.format("Page %d (%d-%d)", pageIndex, firstEntry, lastEntry)
						UIDropDownMenu_AddButton(pageInfo, level)
					end
				else
					renderPagedSoundList(level, soundsToDisplay, menuList.page or 1, subKey)
				end
			end
		elseif level == 4 then
			if type(menuList) ~= "table" or menuList.type ~= "pack" then
				return
			end

			local groupKey = menuList.group
			local subKey = menuList.sub
			local groupData = customHierarchy[groupKey]
			local soundsToDisplay = groupData and groupData[subKey]
			if type(soundsToDisplay) == "table" then
				renderPagedSoundList(level, soundsToDisplay, menuList.page or 1, subKey)
			end
		end

		-- Force all levels to the same width after WoW finishes its own layout
		forceListFrameWidth(level)
	end)

	if not dropdown._previewListenerRegistered and BLU.SoundRegistry and BLU.SoundRegistry.RegisterPreviewListener then
		dropdown._previewListenerRegistered = true
		BLU.SoundRegistry:RegisterPreviewListener(function()
			local maxLevels = UIDROPDOWNMENU_MAXLEVELS or 3
			local maxButtons = UIDROPDOWNMENU_MAXBUTTONS or 32
			for level = 1, maxLevels do
				local listFrame = _G["DropDownList" .. level]
				if listFrame then
					for index = 1, maxButtons do
						local button = _G[listFrame:GetName() .. "Button" .. index]
						local previewButton = button and button.bluPreviewButton
						if previewButton and previewButton.label then
							local isPlaying = BLU.SoundRegistry
								and BLU.SoundRegistry.IsPreviewPlaying
								and BLU.SoundRegistry:IsPreviewPlaying(previewButton.soundId, previewButton.previewKey)
							previewButton.label:SetText(isPlaying and "Stop" or "Play")
						end
					end
				end
			end
		end)
	end

	local selectedValue = BLU.db and BLU.db.selectedSounds and BLU.db.selectedSounds[actualEventType] or "default"

	local selectedText = selectedValue
	if selectedValue == "None" then
		selectedText = "None"
	elseif selectedValue == "default" then
		selectedText = "Default Sound"
	elseif selectedValue == "random" then
		selectedText = "Random"
	else
		local soundInfo = BLU.SoundRegistry and BLU.SoundRegistry.GetSound and BLU.SoundRegistry:GetSound(selectedValue)
		if soundInfo then
			selectedText = soundInfo.name
		end
	end
	UIDropDownMenu_SetText(dropdown, selectedText)
	if dropdown.currentButtonLabel then
		dropdown.currentButtonLabel:SetText(selectedText)
	end
	LayoutControls(updateSoundControlMode(selectedValue))
	RefreshTestButtonState()

	return container, dropdownLabel
end

-- Shared with event and per-faction sound rows.
BLU.CreateSoundDropdown = CreateSoundDropdown

local function CreateScrollableSoundRows(content, header, eventType, rows)
	local spacing = BLU.Modules.design.OptionsLayout
	local stride = spacing.soundRowHeight + spacing.gap
	local scrollHost = CreateFrame("Frame", nil, content)
	scrollHost:SetPoint("TOPLEFT", header.bar, "BOTTOMLEFT", 0, -12)
	scrollHost:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, -32)
	local canvas = BLU.Modules.design:CreateOptionsScrollPage(scrollHost, math.max(1, #rows * stride))
	for index, row in ipairs(rows) do
		CreateSoundDropdown(canvas, eventType, row.label, -((index - 1) * stride), row.triggerId)
	end
end

function BLU.CreateEventSoundPanel(panel, eventType, eventName)
	BLU:PrintDebug("[Options/SoundPanel] Creating event sound panel for '" .. tostring(eventType) .. "'")
	local content = CreateFrame("Frame", nil, panel)
	content:SetPoint("TOPLEFT", 10, -10)
	content:SetPoint("BOTTOMRIGHT", -10, 10)

	local contentBg = content:CreateTexture(nil, "BACKGROUND")
	contentBg:SetAllPoints()
	contentBg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))

	local descriptions = {
		levelup = "A sound for each level-up",
		quest = "Progress and completion sounds",
		reputation = "Reputation gain sounds",
		achievement = "Completion and progress sounds",
		loot = "Item and recipe-drop sounds",
		collectibles = "Permanent collection unlocks",
		tradingpost = "Trading Post activity and rewards",
		honorrank = "Honor milestones, gains and PvP victories",
	}
	local header = BLU.CreatePageHeader(content, {
		title = eventName .. " Sounds",
		icon = BLU.GetOptionIcon(eventType),
		module = eventType,
		loadName = EVENT_MODULE_MAP[eventType] or eventType,
		legacyToggle = eventType == "tradingpost" and BLU.ModuleLegacyToggles.tradingpost or nil,
		description = descriptions[eventType] or ("A sound for " .. eventName),
	})

	local dropY = -56
	local spacing = BLU.Modules.design.OptionsLayout
	local stride = spacing.soundRowHeight + spacing.gap
	if eventType == "quest" then
		CreateSoundDropdown(content, "quest", "Quest Turn-In Sound", dropY, "questturnin")
		CreateSoundDropdown(content, "quest", "Quest Accept Sound", dropY - stride, "questaccept")
		CreateSoundDropdown(content, "quest", "Quest Complete Sound", dropY - 2 * stride, "questcomplete")
		CreateSoundDropdown(content, "quest", "Quest Progress Sound", dropY - 3 * stride, "questprogress")
	elseif eventType == "loot" then
		if BLU.Catalog and BLU.Catalog.target == "forever" then
			CreateSoundDropdown(content, "loot", "Item Looted Sound", dropY, "lootitem")
			CreateSoundDropdown(content, "loot", "Recipe Dropped Sound", dropY - stride, "recipeloot")
		end
	elseif eventType == "collectibles" then
		local rows
		if BLU.Catalog and BLU.Catalog.target == "forever" then
			rows = {
				{ label = "Appearance Collected Sound", triggerId = "appearance" },
				{ label = "Mount Learned Sound", triggerId = "mount" },
				{ label = "Pet Learned Sound", triggerId = "pet" },
				{ label = "Toy Learned Sound", triggerId = "toy" },
			}
			local module = BLU.Modules.collectibles
			local supported = module and module:GetSupportedCategories() or {}
			local availableRows = {}
			for _, row in ipairs(rows) do
				if supported[row.triggerId] then availableRows[#availableRows + 1] = row end
			end
			rows = availableRows
		else
			rows = {
				{ label = "Appearance Collected Sound", triggerId = "transmog" },
				{ label = "Mount Learned Sound", triggerId = "mount" },
				{ label = "Pet Learned Sound", triggerId = "pet" },
				{ label = "Toy Learned Sound", triggerId = "toy" },
			}
		end
		CreateScrollableSoundRows(content, header, eventType, rows)
	elseif eventType == "tradingpost" then
		CreateSoundDropdown(content, eventType, "Trading Post Reward Sound", dropY)
	elseif eventType == "honorrank" and BLU.Catalog and BLU.Catalog.target == "forever" then
		CreateSoundDropdown(content, eventType, eventName .. " Sound", dropY)
		CreateSoundDropdown(content, eventType, "Honor Gained Sound", dropY - stride, "honorgain")
		CreateSoundDropdown(content, eventType, "PvP Victory Sound", dropY - 2 * stride, "pvpvictory")
	elseif eventType == "delvecompanion" then
		CreateSoundDropdown(content, eventType, "Companion Level-Up Sound", dropY)
		CreateSoundDropdown(content, eventType, "Delve Life Lost Sound", dropY - stride, "delvelifelost")
		CreateSoundDropdown(content, eventType, "Delve Life Gained Sound", dropY - 2 * stride, "delvelifegained")
	elseif eventType == "achievement" then
		CreateSoundDropdown(content, eventType, "Task Complete Sound", dropY)
		CreateSoundDropdown(content, eventType, "Task Progress Sound", dropY - stride, "achievementprogress")
	elseif eventType == "battlepet" then
		CreateSoundDropdown(content, eventType, eventName .. " Level-Up Sound", dropY)
		CreateSoundDropdown(content, eventType, "Pet Capture Sound", dropY - stride, "petcapture")
	elseif eventType == "reputation" and BLU.CreateReputationSoundContent then
		BLU.CreateReputationSoundContent(content, header)
	else
		CreateSoundDropdown(content, eventType, eventName .. " Sound", dropY)
	end
end

function BLU.CreateHousingPanel(panel)
	BLU:PrintDebug("[Options/SoundPanel] Creating Housing sound panel")
	local content = CreateFrame("Frame", nil, panel)
	content:SetPoint("TOPLEFT", 10, -10)
	content:SetPoint("BOTTOMRIGHT", -10, 10)

	-- Titlebar: icon + title + module toggle
	local titleBar = CreateFrame("Frame", nil, content, "BackdropTemplate")
	titleBar:SetPoint("TOPLEFT", 0, 0)
	titleBar:SetPoint("TOPRIGHT", 0, 0)
	titleBar:SetHeight(44)
	titleBar:SetBackdrop(BLU.Modules.design.Backdrops.Solid)
	titleBar:SetBackdropColor(BLU.Color("fill", 0.06, 0.10, 0.16, 0.95))
	titleBar:SetBackdropBorderColor(BLU.Color("border", 0.10, 0.20, 0.28, 1))

	local icon = titleBar:CreateTexture(nil, "ARTWORK")
	icon:SetSize(24, 24)
	icon:SetPoint("LEFT", 10, 0)
	icon:SetTexture("Interface\\Icons\\Trade_Blacksmithing")

	local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	title:SetText(BLU.Hex() .. "Housing Sounds|r")

	local switchFrame = CreateFrame("Frame", nil, titleBar)
	switchFrame:SetSize(44, 20)
	switchFrame:SetPoint("RIGHT", -10, 0)

	local switchBg = switchFrame:CreateTexture(nil, "BACKGROUND")
	switchBg:SetAllPoints()
	switchBg:SetTexture("Interface\\Buttons\\WHITE8x8")

	local toggle = CreateFrame("Button", nil, switchFrame)
	toggle:SetSize(18, 18)
	toggle:EnableMouse(true)

	local toggleBg = toggle:CreateTexture(nil, "ARTWORK")
	toggleBg:SetAllPoints()
	toggleBg:SetTexture("Interface\\Buttons\\WHITE8x8")
	toggleBg:SetVertexColor(1, 1, 1, 1)

	local status = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	status:SetPoint("RIGHT", switchFrame, "LEFT", -6, 0)

	local function UpdateToggleState(enabled)
		toggle:ClearAllPoints()
		if enabled then
			toggle:SetPoint("RIGHT", switchFrame, "RIGHT", -1, 0)
			switchBg:SetVertexColor(unpack(BLU.Modules.design.Colors.Primary))
			status:SetText("|cff00ff00ON|r")
		else
			toggle:SetPoint("LEFT", switchFrame, "LEFT", 1, 0)
			switchBg:SetVertexColor(0.3, 0.3, 0.3, 1)
			status:SetText("|cffff0000OFF|r")
		end
	end

	local function IsModuleEnabled()
		if not (BLU.db) then return true end
		local modules = BLU.db.modules
		if modules and modules.housing ~= nil then return modules.housing ~= false end
		if BLU.db.enableHousing ~= nil then return BLU.db.enableHousing ~= false end
		return true
	end

	local function SetModuleEnabledState(enabled)
		BLU.db.modules = BLU.db.modules or {}
		BLU.db.modules.housing = enabled
		BLU.db.enableHousing = enabled
	end

	UpdateToggleState(IsModuleEnabled())

	toggle:SetScript("OnClick", function()
		if not (BLU.db) then return end
		local newState = not IsModuleEnabled()
		SetModuleEnabledState(newState)
		BLU:PrintDebug("[Options/SoundPanel] Toggled Housing module to " .. tostring(newState))
		UpdateToggleState(newState)
		if newState then
			if BLU.LoadModule then BLU:LoadModule("features", "housing") end
		else
			if BLU.UnloadModule then BLU:UnloadModule("housing") end
		end
		_G.RGXFramework:After(0, function()
			if toggle and toggle:IsVisible() then UpdateToggleState(IsModuleEnabled()) end
		end)
	end)

	-- Sound dropdowns directly below titleBar
	CreateSoundDropdown(content, "housing", "House XP Gained Sound", -54, "housingxpgained")
	CreateSoundDropdown(content, "housing", "House Leveled Up Sound", -124, "housingleveledup")
	CreateSoundDropdown(content, "housing", "House Rewards Received Sound", -194, "housingrewardsreceived")
	CreateSoundDropdown(content, "housing", "New Decor Collected Sound", -264, "housingdecorcollected")
end


function SoundPanel:Init()
	BLU:PrintDebug("[SoundPanel] Sound panel module initialized")
end

BLU.CreateSoundDropdown = CreateSoundDropdown

if BLU.RegisterModule then
	BLU:RegisterModule(SoundPanel, "sound_panel", "Sound Panel")
end
