--=====================================================================================
-- BLU - interface/options/combat.lua
-- Combat options panel
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

local catalogPages = BLU.Catalog and BLU.Catalog.combatTriggerPages or {
    {
        { id = "combat_start_sound", title = "Enter Combat" },
        { id = "combat_end_sound", title = "Leave Combat" },
    },
    {
        { id = "lust_sound", title = "Lust / Heroism Sound" },
        { id = "power_infusion", title = "Power Infusion Sound" },
        { id = "execute_window", title = "Execute Window Sound (target < 20%)" },
        { id = "critical_hit", title = "Critical Hit Sound" },
        { id = "critical_heal", title = "Your Critical Heals" },
    },
    {
        { id = "low_health", title = "Low Health Sound (< 35%)" },
        { id = "resource_low", title = "Low Resource Sound (< 20%)" },
        { id = "resource_capped", title = "Resource Capped Sound" },
        { id = "critical_heal_received", title = "Critical Heals On You" },
    },
    {
        { id = "interrupt", title = "Interrupt Sound" },
    },
    {
        { id = "encounterstart", title = "Boss Encounter Start Sound" },
        { id = "encounterend", title = "Boss Encounter End (Victory or Wipe)" },
        { id = "encountervictory", title = "Boss Encounter Victory Sound" },
    },
    {
        { id = "combat_music_track", title = "Combat Music (General)" },
        { id = "combat_boss_music_track", title = "Combat Music (Boss)" },
    },
}
local catalogTabs = BLU.Catalog and BLU.Catalog.combatPageTabs
    or { "Combat", "Offensive", "Defensive", "Control", "Encounters", "Music" }
local standalone = BLU.Catalog and BLU.Catalog.standaloneCombatPages or {}
local COMBAT_PAGE_TABS, COMBAT_TRIGGER_PAGES = {}, {}
local pageLabels = { Combat = "Combat State", Control = "Crowd Control" }
for index, name in ipairs(catalogTabs) do
    if name == "Encounters" or name == "Music" then
        -- On these clients the Combat switch still owns both sets of rows.
        local boss = name == "Encounters"
        standalone[boss and "encounters" or "music"] = {
            title = boss and "Boss Encounters" or "Combat Music",
            description = boss and "Boss pulls, victories and wipes; uses the Combat switch"
                or "General and boss tracks; uses the Combat switch",
            triggers = catalogPages[index],
        }
    else
        COMBAT_PAGE_TABS[#COMBAT_PAGE_TABS + 1] = pageLabels[name] or name
        COMBAT_TRIGGER_PAGES[#COMBAT_TRIGGER_PAGES + 1] = catalogPages[index]
    end
end
local COMBAT_OFFENSIVE_PAGE = 2
local COMBAT_SINGLE_COLUMN_MAX = 4
local COMBAT_ROW_POOL = 8

local function EnsureCombatDB()
    if not BLU or not BLU.db then
        return nil
    end

    BLU.db.combat = BLU.db.combat or {}
    BLU.db.combat.selectedSounds = BLU.db.combat.selectedSounds or {}
    BLU.db.combat.soundVolumes = BLU.db.combat.soundVolumes or {}
    BLU.db.modules = BLU.db.modules or {}

    return BLU.db.combat
end

local function GetSelectedSound(triggerId)
    local combat = EnsureCombatDB()
    return combat and combat.selectedSounds[triggerId] or "None"
end

local function SetSelectedSound(triggerId, soundId)
    local combat = EnsureCombatDB()
    if combat then
        combat.selectedSounds[triggerId] = soundId
    end
end

local function GetSelectedVolume(triggerId)
    local combat = EnsureCombatDB()
    return (combat and combat.soundVolumes[triggerId]) or "medium"
end

local function SetSelectedVolume(triggerId, volume)
    local combat = EnsureCombatDB()
    if combat then
        combat.soundVolumes[triggerId] = volume
    end
end

local function IsCombatModuleEnabled()
    if not BLU or not BLU.db then
        return true
    end

    local modules = BLU.db.modules
    if not modules or modules.combat == nil then
        return true
    end

    return modules.combat ~= false
end

local function SetCombatModuleEnabled(enabled)
    BLU.db.modules = BLU.db.modules or {}
    BLU.db.modules.combat = enabled == true
end

local function HasEntries(groupData)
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

local function CountEntries(groupKey, hierarchy)
    local groupData = hierarchy[groupKey]
    if type(groupData) ~= "table" then
        return 0
    end

    if groupKey == "BLU WoW Defaults" or groupKey == "User Custom Sounds" then
        return #groupData
    end

    local count = 0
    for _, packSounds in pairs(groupData) do
        count = count + #packSounds
    end
    return count
end

local function ResolveDisplayText(value, hierarchy)
    if value == "None" then
        return "None"
    end

    if value == "random" then
        return "Random"
    end

    local function walk(node)
        if type(node) ~= "table" then
            return nil
        end

        if node.id == value then
            return node.name
        end

        for _, child in pairs(node) do
            local match = walk(child)
            if match then
                return match
            end
        end

        return nil
    end

    return walk(hierarchy) or "Select Sound"
end

local function GetCombatHierarchy()
    local hierarchy = {
        ["BLU WoW Defaults"] = {},
        ["BLU Other Game Sounds"] = {},
        ["User Custom Sounds"] = {},
        ["Shared Media"] = {},
    }

    if BLU.SoundRegistry and BLU.SoundRegistry.GetSoundsGroupedForUI then
        hierarchy = BLU.SoundRegistry:GetSoundsGroupedForUI("combat") or hierarchy
    end

    return hierarchy
end

local function FlattenHierarchySounds(hierarchy)
    local sounds = {}

    local function addEntry(entry)
        if type(entry) == "table" and type(entry.id) == "string" then
            table.insert(sounds, entry)
        end
    end

    for _, groupKey in ipairs({"BLU WoW Defaults", "BLU Other Game Sounds", "User Custom Sounds", "Shared Media"}) do
        local groupData = hierarchy[groupKey]
        if type(groupData) == "table" then
            if groupKey == "BLU WoW Defaults" or groupKey == "User Custom Sounds" then
                for _, entry in ipairs(groupData) do
                    addEntry(entry)
                end
            else
                for _, packEntries in pairs(groupData) do
                    for _, entry in ipairs(packEntries) do
                        addEntry(entry)
                    end
                end
            end
        end
    end

    return sounds
end

local function PlayCombatTriggerPreview(triggerId)
    local hierarchy = GetCombatHierarchy()
    local selected = GetSelectedSound(triggerId)
    local volume = GetSelectedVolume(triggerId)

    if selected == "None" then
        BLU:Print("|cff00ccffBLU:|r No sound selected for this combat trigger.")
        return
    end

    if selected == "random" then
        local pool = FlattenHierarchySounds(hierarchy)
        if #pool == 0 then
            BLU:Print("|cff00ccffBLU:|r No sounds available to preview.")
            return
        end
        selected = pool[math.random(#pool)].id
    end

    if BLU.SoundRegistry and BLU.SoundRegistry.PreviewSound then
        BLU.SoundRegistry:PreviewSound(selected, {
            categoryOverride = "combat",
            volumeSettingOverride = volume,
            triggerIdOverride = triggerId,
            forceMusicPreview = triggerId == "combat_music_track" or triggerId == "combat_boss_music_track",
            previewKey = "combat:" .. tostring(triggerId),
        })
    end
end

local function SelectionHasVolumeVariants(selectionValue)
    if selectionValue == "None" or selectionValue == "random" or selectionValue == "default" then
        return false
    end

    if not (BLU.SoundRegistry and BLU.SoundRegistry.GetSound) then
        return false
    end

    local soundInfo = BLU.SoundRegistry:GetSound(selectionValue)
    return soundInfo and soundInfo.hasVolumeVariants == true or false
end

local function BuildSoundButtonMenu(dropdownFrame, getTriggerId, labelFontString, onSelectionChanged)
    local hierarchy = GetCombatHierarchy()

	local function onSelected(value)
		local triggerId = getTriggerId()
		if not triggerId then
			return
		end

		SetSelectedSound(triggerId, value)
		labelFontString:SetText(ResolveDisplayText(value, hierarchy))
		if onSelectionChanged then
			onSelectionChanged()
		end
		CloseDropDownMenus()
	end

    dropdownFrame.initialize = function(_, level, menuList)
        local MAX_SOUNDS_PER_MENU_PAGE = 24
        level = level or 1
        local RGX = _G.RGXFramework
        local Drops = RGX:GetDropdowns()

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

        local function getDropDownListFrame(levelToUse)
            return Drops:GetListFrame(levelToUse)
        end

        local baseMinWidth = 220

        local function getMinWidthForLevel(levelToUse)
            if (levelToUse or 1) <= 1 then
                return baseMinWidth
            end

            return math.max(150, math.floor(baseMinWidth * 0.58))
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
                    if button.bluCountLabel then
                        button.bluCountLabel:Hide()
                    end
                end
            end
        end

        local function formatTopLevelGroupLabel(groupKey, count)
            local text = tostring(groupKey or "")
            if groupKey == "BLU Other Game Sounds" or groupKey == "Shared Media" then
                text = "|cffffff00" .. text .. "|r"
            end

            return text .. " (" .. tostring(count or 0) .. ")"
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
                        local playing, status = BLU.SoundRegistry:PreviewSound(btn.soundId, {
                            categoryOverride = "combat",
                            volumeSettingOverride = GetSelectedVolume(getTriggerId()),
                            triggerIdOverride = getTriggerId(),
                            forceMusicPreview = getTriggerId() == "combat_music_track" or getTriggerId() == "combat_boss_music_track",
                            previewKey = "combat:inline:" .. tostring(getTriggerId()) .. ":" .. tostring(btn.soundId),
                        })
                        if btn.label then
                            btn.label:SetText((playing and status == "playing") and "Stop" or "Play")
                        end
                        if dropdownFrame._refreshInlinePreviewButtons then
                            dropdownFrame:_refreshInlinePreviewButtons()
                        end
                        if _G.RGXFramework and _G.RGXFramework.After then
                            _G.RGXFramework:After(0, function()
                                if dropdownFrame and dropdownFrame._refreshInlinePreviewButtons then
                                    dropdownFrame:_refreshInlinePreviewButtons()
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
                    GameTooltip:AddLine(isPlaying and "Click to stop this preview." or "Click to preview this sound.", 0.7, 0.7, 0.7, true)
                    GameTooltip:Show()
                end)
                previewButton:SetScript("OnLeave", function(btn)
                    btn:SetBackdropColor(BLU.Color("fill", 0.08, 0.10, 0.13, 0.95))
                    btn:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
                    GameTooltip:Hide()
                end)

                local previewLabel = previewButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                previewLabel:SetPoint("CENTER", 0, 0)
                previewLabel:SetText("Play")
                previewLabel:SetTextColor(unpack(BLU.Modules.design.Colors.Primary))
                previewButton.label = previewLabel
                button.bluPreviewButton = previewButton
            end

            previewButton.previewKey = "combat:inline:" .. tostring(getTriggerId()) .. ":" .. tostring(soundId)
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

        dropdownFrame._refreshInlinePreviewButtons = refreshVisibleInlinePreviewButtons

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

        local function addSoundSelectEntry(levelToUse, soundId, soundName, parentLabel)
            local triggerId = getTriggerId()
            local trimmedSoundName = trimSoundNameForSubmenu(soundName, parentLabel)
            local maxChars = 46
            if levelToUse >= 3 then
                maxChars = 120
            elseif levelToUse >= 2 then
                maxChars = 60
            end
            local displayText, wasTruncated = shortenLabel(trimmedSoundName, maxChars)
            local info = UIDropDownMenu_CreateInfo()
            info.text = displayText
            info.value = soundId
            info.func = function()
                onSelected(soundId)
            end
            info.checked = triggerId and GetSelectedSound(triggerId) == soundId
            if wasTruncated or trimmedSoundName ~= soundName then
                info.tooltipTitle = soundName
            end
            UIDropDownMenu_AddButton(info, levelToUse)
            attachInlinePreviewButton(levelToUse, soundId)
        end

        local function renderPagedSoundList(levelToUse, sounds, page, parentLabel)
            table.sort(sounds, function(a, b)
                return tostring(a.name or "") < tostring(b.name or "")
            end)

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

            for index = startIndex, endIndex do
                local sound = sounds[index]
                addSoundSelectEntry(levelToUse, sound.id, sound.name, parentLabel)
            end
        end

        resetDropDownListFrame(level)
        hideInlinePreviewButtons(level)
        refreshVisibleInlinePreviewButtons()

        if level == 1 then
            local noneInfo = UIDropDownMenu_CreateInfo()
            noneInfo.text = "|cffff6666None|r"
            noneInfo.checked = GetSelectedSound(getTriggerId()) == "None"
            noneInfo.func = function() onSelected("None") end
            UIDropDownMenu_AddButton(noneInfo, level)

            local randomInfo = UIDropDownMenu_CreateInfo()
            randomInfo.text = "|cff66ff66Random|r"
            randomInfo.checked = GetSelectedSound(getTriggerId()) == "random"
            randomInfo.func = function() onSelected("random") end
            UIDropDownMenu_AddButton(randomInfo, level)

            local spacer = UIDropDownMenu_CreateInfo()
            spacer.notClickable = true
            spacer.notCheckable = true
            UIDropDownMenu_AddButton(spacer, level)

            for _, groupKey in ipairs({"BLU WoW Defaults", "BLU Other Game Sounds", "User Custom Sounds", "Shared Media"}) do
                if HasEntries(hierarchy[groupKey]) then
                    local count = CountEntries(groupKey, hierarchy)
                    if count > 0 then
                        local info = UIDropDownMenu_CreateInfo()
                        info.text = formatTopLevelGroupLabel(groupKey, count)
                        info.notCheckable = true
                        info.hasArrow = true
                        info.menuList = groupKey
                        UIDropDownMenu_AddButton(info, level)
                    end
                end
            end
        elseif level == 2 then
            local groupKey = menuList
            local groupData = hierarchy[groupKey]
            if type(groupData) ~= "table" then
                return
            end

            if groupKey == "BLU WoW Defaults" or groupKey == "User Custom Sounds" then
                table.sort(groupData, function(a, b) return tostring(a.name or "") < tostring(b.name or "") end)
                for _, entry in ipairs(groupData) do
                    addSoundSelectEntry(level, entry.id, entry.name)
                end
            else
                local sortedSubKeys = {}
                for subKey in pairs(groupData) do
                    table.insert(sortedSubKeys, subKey)
                end
                table.sort(sortedSubKeys)

                for _, subKey in ipairs(sortedSubKeys) do
                    local sounds = groupData[subKey]
                    local pageCount = math.max(1, math.ceil(#sounds / MAX_SOUNDS_PER_MENU_PAGE))
                    local displaySubKey, subKeyTruncated = shortenLabel(subKey, 60)
                    local info = UIDropDownMenu_CreateInfo()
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
            local groupData = hierarchy[groupKey]
            local soundsToDisplay = groupData and groupData[subKey]
            if type(soundsToDisplay) ~= "table" then
                return
            end

            if menuList.type == "pack_pages" then
                table.sort(soundsToDisplay, function(a, b) return tostring(a.name or "") < tostring(b.name or "") end)
                local pageCount = math.max(1, math.ceil(#soundsToDisplay / MAX_SOUNDS_PER_MENU_PAGE))
                for pageIndex = 1, pageCount do
                    local firstEntry = ((pageIndex - 1) * MAX_SOUNDS_PER_MENU_PAGE) + 1
                    local lastEntry = math.min(#soundsToDisplay, firstEntry + MAX_SOUNDS_PER_MENU_PAGE - 1)
                    local info = UIDropDownMenu_CreateInfo()
                    info.notCheckable = true
                    info.hasArrow = true
                    info.menuList = {group = groupKey, sub = subKey, type = "pack", page = pageIndex}
                    info.text = string.format("Page %d (%d-%d)", pageIndex, firstEntry, lastEntry)
                    UIDropDownMenu_AddButton(info, level)
                end
            else
                renderPagedSoundList(level, soundsToDisplay, menuList.page or 1, subKey)
            end
        elseif level == 4 then
            if type(menuList) ~= "table" or menuList.type ~= "pack" then
                return
            end

            local groupKey = menuList.group
            local subKey = menuList.sub
            local groupData = hierarchy[groupKey]
            local soundsToDisplay = groupData and groupData[subKey]
            if type(soundsToDisplay) == "table" then
                renderPagedSoundList(level, soundsToDisplay, menuList.page or 1, subKey)
            end
        end

        forceListFrameWidth(level)
    end
end

BLU._combatInlinePreviewListenerRegistered = BLU._combatInlinePreviewListenerRegistered or false
if not BLU._combatInlinePreviewListenerRegistered then
    BLU._combatInlinePreviewListenerRegistered = true
    if BLU.SoundRegistry and BLU.SoundRegistry.RegisterPreviewListener then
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
end

	local function CreateVolumeControl(parent, getTriggerId)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetHeight(18)

	local button = CreateFrame("Button", nil, frame)
	button:SetAllPoints(frame)
	button:SetHeight(18)

	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetTextColor(BLU.Color("text", 0.70, 0.78, 0.86))
	label:SetPoint("TOP", button, "BOTTOM", 0, -2)
	label:Hide()

	button:SetScript("OnEnter", function() label:Show() end)
	button:SetScript("OnLeave", function() label:Hide() end)

	local track = frame:CreateTexture(nil, "ARTWORK")
	track:SetHeight(4)
	track:SetPoint("LEFT", button, "LEFT", 0, 0)
	track:SetPoint("RIGHT", button, "RIGHT", 0, 0)
	track:SetPoint("CENTER", button, "CENTER", 0, 0)
	track:SetColorTexture(BLU.Color("fill", 0.14, 0.20, 0.28, 1))

	local fill = frame:CreateTexture(nil, "ARTWORK")
	fill:SetHeight(4)
	fill:SetPoint("LEFT", track, "LEFT", 0, 0)
	fill:SetColorTexture(unpack(BLU.Modules.design.Colors.Primary))

	local thumb = frame:CreateTexture(nil, "ARTWORK")
	thumb:SetSize(8, 8)
	thumb:SetTexture("Interface\\Buttons\\WHITE8x8")
	thumb:SetVertexColor(1, 1, 1, 1)

	local function apply(volume)
		local triggerId = getTriggerId()
		if not triggerId then
			return
		end

		if volume == "low" then
			-- nothing
		elseif volume == "high" then
			-- nothing
		else
			volume = "medium"
		end

		SetSelectedVolume(triggerId, volume)

		local function updateVisuals()
			local trackWidth = track:GetWidth()
			if trackWidth < 1 then return false end
			local pct = 0.50
			if volume == "low" then
				pct = 0.15
			elseif volume == "high" then
				pct = 0.85
			end
			local fillW = math.max(4, trackWidth * pct)
			fill:SetWidth(fillW)
			thumb:ClearAllPoints()
			thumb:SetPoint("CENTER", track, "LEFT", fillW, 0)
			label:SetText(volume:gsub("^%l", string.upper))
			return true
		end

		if not updateVisuals() then
			frame:SetScript("OnUpdate", function()
				if updateVisuals() then
					frame:SetScript("OnUpdate", nil)
				end
			end)
		end
	end

	button:SetScript("OnMouseDown", function(self)
		local cursorX = GetCursorPosition()
		local scale = self:GetEffectiveScale()
		local left = self:GetLeft() and (self:GetLeft() * scale) or 0
		local width = math.max(1, (self:GetWidth() or 1) * scale)
		local percent = math.max(0, math.min(1, (cursorX - left) / width))
		if percent < 0.34 then
			apply("low")
		elseif percent > 0.66 then
			apply("high")
		else
			apply("medium")
		end
	end)

	button:SetScript("OnMouseWheel", function()
		local triggerId = getTriggerId()
		if not triggerId then
			return
		end

		local current = GetSelectedVolume(triggerId)
		if current == "low" then
			apply("medium")
		elseif current == "medium" then
			apply("high")
		else
			apply("low")
		end
	end)
	button:EnableMouseWheel(true)

	apply(GetSelectedVolume(getTriggerId()))
	frame.Refresh = function()
		local triggerId = getTriggerId()
		if not triggerId then
			return
		end
		apply(GetSelectedVolume(triggerId))
	end
    frame:HookScript("OnSizeChanged", function() frame:Refresh() end)
    frame:HookScript("OnShow", function() frame:Refresh() end)

	return frame
	end

	local function CreateCombatRow(parent)
	local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	row:SetHeight(68)
	BLU.Modules.design:ApplyBackdrop(row, "Solid", {0.08, 0.11, 0.15, 0.92}, {0.14, 0.20, 0.28, 1})

	local title = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 10, -6)
	title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -6)
	title:SetJustifyH("LEFT")
	title:SetTextColor(BLU.TextColor("primary"))

	local dropdownButton = CreateFrame("Button", nil, row, "BackdropTemplate")
    dropdownButton:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    dropdownButton:SetHeight(22)
    dropdownButton:SetWidth(220)
    dropdownButton:SetBackdrop(BLU.Modules.design.Backdrops.Button)
    dropdownButton:SetBackdropColor(BLU.Color("fill", 0.10, 0.14, 0.19, 0.96))
    dropdownButton:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
    dropdownButton:RegisterForClicks("LeftButtonUp")

    local dropdownLabel = dropdownButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dropdownLabel:SetPoint("LEFT", 8, 0)
    dropdownLabel:SetPoint("RIGHT", -18, 0)
    dropdownLabel:SetJustifyH("LEFT")
    dropdownLabel:SetWordWrap(false)
    dropdownLabel:SetMaxLines(1)
    dropdownLabel:SetTextColor(BLU.Color("text", 0.84, 0.84, 0.84, 1))
    dropdownLabel:SetText("Select Sound")

    local dropdownArrow = dropdownButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dropdownArrow:SetPoint("RIGHT", -6, 0)
    dropdownArrow:SetText("v")
    dropdownArrow:SetTextColor(BLU.Color("text", 0.70, 0.78, 0.86, 1))

	local dropdownFrame = CreateFrame("Frame", nil, row, "UIDropDownMenuTemplate")
	dropdownFrame.displayMode = "MENU"
	BuildSoundButtonMenu(dropdownFrame, function()
		return row._combatTriggerId
	end, dropdownLabel, function() row:Refresh() end)

	dropdownButton:SetScript("OnClick", function(self)
		if not row._combatTriggerId then
			return
		end

		BuildSoundButtonMenu(dropdownFrame, function()
			return row._combatTriggerId
		end, dropdownLabel, function() row:Refresh() end)
		ToggleDropDownMenu(1, nil, dropdownFrame, self, 0, 0)
	end)
    dropdownButton:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
    end)
    dropdownButton:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
    end)

    local volumeControl = CreateVolumeControl(row, function()
        return row._combatTriggerId
    end)

	local testButton = BLU.Modules.design:CreateButton(row, "Test", 60, 22)
    testButton:SetScript("OnClick", function()
        if row._combatTriggerId then
            PlayCombatTriggerPreview(row._combatTriggerId)
        end
    end)

    local function RefreshTestButtonState()
        local isPlaying = row._combatTriggerId
            and BLU.SoundRegistry
            and BLU.SoundRegistry.IsPreviewPlaying
            and BLU.SoundRegistry:IsPreviewPlaying(GetSelectedSound(row._combatTriggerId), "combat:" .. tostring(row._combatTriggerId))
        testButton:SetText(isPlaying and "Stop" or "Test")
    end

    if BLU.SoundRegistry and BLU.SoundRegistry.RegisterPreviewListener then
        BLU.SoundRegistry:RegisterPreviewListener(function()
            if testButton and testButton:IsVisible() then
                RefreshTestButtonState()
            end
        end)
    end

	local function LayoutControls(showVolume)
		dropdownButton:ClearAllPoints()
		volumeControl:ClearAllPoints()
		testButton:ClearAllPoints()

		dropdownButton:SetPoint("LEFT", row, "LEFT", 10, 0)
		dropdownButton:SetPoint("TOP", title, "BOTTOM", 0, -8)
		local width = row:GetWidth() or 300
		dropdownButton:SetWidth(BLU.Modules.design:GetSoundSelectorWidth(width))

		testButton:SetPoint("RIGHT", row, "RIGHT", -10, 0)
		testButton:SetPoint("TOP", title, "BOTTOM", 0, -8)

		if showVolume then
			volumeControl:SetPoint("TOP", dropdownButton, "TOP", 0, -2)
			volumeControl:SetPoint("LEFT", dropdownButton, "RIGHT", 12, 0)
			volumeControl:SetPoint("RIGHT", testButton, "LEFT", -12, 0)
			volumeControl:Show()
			volumeControl.Refresh()
		else
			volumeControl:Hide()
		end
	end

	row.Refresh = function()
		if not row._combatTriggerId then
			title:SetText("")
			dropdownLabel:SetText("Select Sound")
			volumeControl:Hide()
			LayoutControls(false)
			return
		end

		local selectedSound = GetSelectedSound(row._combatTriggerId)
		local showVolume = SelectionHasVolumeVariants(selectedSound)

		BLU:PrintDebug("[CombatRow] Refresh triggerId=" .. tostring(row._combatTriggerId) .. " selectedSound=" .. tostring(selectedSound) .. " showVolume=" .. tostring(showVolume))

		if selectedSound and BLU.SoundRegistry and BLU.SoundRegistry.GetSound then
			local info = BLU.SoundRegistry:GetSound(selectedSound)
			BLU:PrintDebug("[CombatRow] GetSound info=" .. tostring(info and "table" or "nil") .. " hasVolumeVariants=" .. tostring(info and info.hasVolumeVariants))
		end

		title:SetText(row._combatTriggerTitle or "")
		dropdownLabel:SetText(ResolveDisplayText(selectedSound, GetCombatHierarchy()))

		if showVolume then
			volumeControl:Show()
			volumeControl:Refresh()
		else
			volumeControl:Hide()
		end

		LayoutControls(showVolume)
        RefreshTestButtonState()
	end

    function row:SetTriggerInfo(triggerInfo)
        self._combatTriggerId = triggerInfo and triggerInfo.id or nil
        self._combatTriggerTitle = triggerInfo and triggerInfo.title or ""
        self:Refresh()
    end

    return row
end

local function CreateStandaloneCombatPage(panel, pageInfo, icon)
    for _, child in ipairs({panel:GetChildren()}) do
        child:Hide()
        child:SetParent(nil)
    end
    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)
    local contentBg = content:CreateTexture(nil, "BACKGROUND")
    contentBg:SetAllPoints()
    contentBg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))
    if not EnsureCombatDB() then return end
    BLU.CreatePageHeader(content, {
        title = pageInfo.title, icon = icon, module = pageInfo.module,
        loadName = pageInfo.loadName, description = pageInfo.description,
    })
    for index, trigger in ipairs(pageInfo.triggers or {}) do
        local row = CreateCombatRow(content)
        row:SetPoint("TOPLEFT", 0, -56 - (index - 1) * 76)
        row:SetPoint("TOPRIGHT", 0, -56 - (index - 1) * 76)
        row:SetTriggerInfo(trigger)
    end
end

function BLU.CreateCombatPagePanel(panel, tabInfo)
    local pageInfo = standalone[tabInfo.pageKind]
    if pageInfo then CreateStandaloneCombatPage(panel, pageInfo, tabInfo.icon or pageInfo.icon) end
end

function BLU.CreateSoundSubpages(content, labels, maxColumns)
    local columns = math.min(#labels, maxColumns or #labels)
    local rows = math.ceil(#labels / columns)
    local tabHost = CreateFrame("Frame", nil, content)
    tabHost:SetPoint("TOPLEFT", 0, -50)
    tabHost:SetPoint("TOPRIGHT", 0, -50)
    tabHost:SetHeight(rows * 22)

    local pagerHost = CreateFrame("Frame", nil, content)
    pagerHost:SetPoint("TOPLEFT", tabHost, "BOTTOMLEFT", 0, -6)
    pagerHost:SetPoint("BOTTOMRIGHT", 0, 0)
    if #labels == 1 then
        tabHost:Hide()
        pagerHost:ClearAllPoints()
        pagerHost:SetPoint("TOPLEFT", 0, -50)
        pagerHost:SetPoint("BOTTOMRIGHT", 0, 0)
    end

    local segments
    local pagerOpts = {
        pages = #labels,
        tabs = labels,
        tabHost = tabHost,
        tabAlign = "center",
        onPageChanged = function()
            if segments then segments:Refresh() end
        end,
    }
    -- Subpages use rounded pills, not the top-level feature buttons' cut corners.
    -- Build their chrome once through the framework's pill style.
    local design = _G.RGXFramework:GetDesign()
    local pager
    if design and type(design.WithStyle) == "function" then
        design:WithStyle("materialround", function()
            pager = _G.RGXFramework:GetUI():CreatePager(pagerHost, pagerOpts)
        end)
    else
        pager = _G.RGXFramework:GetUI():CreatePager(pagerHost, pagerOpts)
    end
    if pager.pillTabs and pager.pillTabs.buttons then
        pager.pillTabs:Refresh()
    end
    local tabs = BLU.Modules and BLU.Modules.tabs
    if pager.pillTabs and tabs and tabs.CreateCombatSegments then
        segments = tabs:CreateCombatSegments(tabHost, pager, labels, columns)
    elseif pager.pillTabs and maxColumns then
        local bar = pager.pillTabs
        local function LayoutTabs()
            local width = math.max(1, (tabHost:GetWidth() - (columns - 1) * 4) / columns)
            for i, button in ipairs(bar.buttons) do
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", tabHost, "TOPLEFT",
                    ((i - 1) % columns) * (width + 4), -math.floor((i - 1) / columns) * 22)
                button:SetWidth(width)
            end
        end
        bar:HookScript("OnSizeChanged", LayoutTabs)
        bar:HookScript("OnShow", LayoutTabs)
        LayoutTabs()
    end
    return pager, segments
end

function BLU.CreateCombatPanel(panel)
    for _, child in ipairs({panel:GetChildren()}) do
        child:Hide()
        child:SetParent(nil)
    end
    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)
    local contentBg = content:CreateTexture(nil, "BACKGROUND")
    contentBg:SetAllPoints()
    contentBg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))
    if not EnsureCombatDB() then return end
    BLU.CreatePageHeader(content, {
        title = "Player Combat", icon = "Interface\\Icons\\Ability_Warrior_Charge",
        module = "combat", description = "Your character entering, leaving and acting in combat",
    })
    local pager, segments = BLU.CreateSoundSubpages(content, COMBAT_PAGE_TABS)
    panel.combatPager, panel.combatSegments = pager, segments
    local offensivePage = BLU.Catalog and BLU.Catalog.combatOffensivePage or COMBAT_OFFENSIVE_PAGE
    for pageIndex, triggers in ipairs(COMBAT_TRIGGER_PAGES) do
        local pageFrame = pager.frames[pageIndex]
        local columns = pageIndex == offensivePage and 2 or 1
        local rowCap = columns == 2 and COMBAT_ROW_POOL or COMBAT_SINGLE_COLUMN_MAX
        local visibleCount = math.min(#triggers, rowCap)
        local rows = {}
        for index = 1, COMBAT_ROW_POOL do
            local row = CreateCombatRow(pageFrame)
            row:SetTriggerInfo(triggers[index])
            if not triggers[index] then row:Hide() end
            rows[index] = row
        end

        local function LayoutRows()
            local availableWidth = pageFrame:GetWidth() or 600
            local gap = 8
            local rowWidth = columns == 2 and math.max(120, (availableWidth - gap) / 2) or availableWidth
            local visualRows = math.max(1, math.ceil(visibleCount / columns))
            local availableHeight = pageFrame:GetHeight() or 300
            if availableHeight <= 0 then availableHeight = 300 end
            local rowHeight = math.min(68, (availableHeight - gap * (visualRows - 1)) / visualRows)
            for index, row in ipairs(rows) do
                if index <= visibleCount then
                    row:Show()
                    local column = (index - 1) % columns
                    local visualRow = math.floor((index - 1) / columns)
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", column * (rowWidth + gap), -(visualRow * (rowHeight + gap)))
                    row:SetSize(rowWidth, rowHeight)
                else
                    row:Hide()
                end
                row:Refresh()
            end
        end
        pageFrame:HookScript("OnSizeChanged", LayoutRows)
        pageFrame:HookScript("OnShow", LayoutRows)
        LayoutRows()
    end
end
