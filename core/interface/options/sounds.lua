--=====================================================================================
-- BLU - interface/options/sounds.lua
-- Sound options panel
--=====================================================================================

local addonName = ...
local ADDON_PATH = "Interface\\AddOns\\" .. addonName .. "\\"
local BLU = _G["BLU"]

local Sounds = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["sounds"] = Sounds

local function ShowAddSoundDialog(parent)
    local design = BLU.Modules.design
    local dialog = parent.addSoundDialog
    if not dialog then
        local ui = _G.RGXFramework:GetUI()
        design:Build(function()
            dialog = ui:CreateConfigDialog(parent, {
                title = "Add Custom Sound", width = 418, height = 198, square = not design:IsOverride(),
            })
            dialog:SetPoint("CENTER", BLU.OptionsPanel or UIParent, "CENTER")
            dialog.closeButton:Hide()
            if not design:IsOverride() then
                dialog:SetPanelColor(design.ListSkin.surface, design.ListSkin.border, 0.98)
            end

            local note = ui:CreateLabel(dialog, {
                width = 386,
                text = "Put an .ogg, .mp3, or .wav in BLU_Sounds next to your addons. Enter its filename or full Interface\\AddOns path.",
            })
            note:SetPoint("TOPLEFT", 16, -44)

            local control = ui:CreateTextInput(dialog, { label = "", width = 386 })
            control:SetPoint("TOPLEFT", 16, -91)
            local input = control.input
            input:ClearAllPoints()
            input:SetPoint("LEFT", control, "LEFT")
            input:SetMaxLetters(255)
            control.resetButton:Hide()
            dialog.input = input

            local feedback = ui:CreateLabel(dialog, { width = 386, color = "muted" })
            feedback:SetPoint("TOPLEFT", 16, -120)
            dialog.feedback = feedback

            local function add()
                local value = input:GetText():match("^%s*(.-)%s*$")
                if value == "" then feedback:SetText("Enter a filename or full path.") return end
                local userSounds = BLU.Modules.usersounds
                if not userSounds or not userSounds.AddCustomSound then
                    feedback:SetText("Custom sounds are not ready yet.") return
                end
                local ok, result = userSounds:AddCustomSound(value)
                if ok then
                    dialog:Hide()
                    BLU:Print("Added custom sound: " .. tostring(result))
                else
                    feedback:SetText("WoW could not play that file. Check the path or restart WoW if you just copied it.")
                    BLU:PrintDebug("[Options/Sounds] " .. tostring(result))
                end
            end

            local confirm = ui:CreateButton(dialog, { text = ADD or "Add", width = 84, height = 24, onClick = add })
            confirm:SetPoint("BOTTOMRIGHT", -108, 14)
            local cancel = ui:CreateButton(dialog, {
                text = CANCEL or "Cancel", width = 84, height = 24,
                onClick = function() dialog:Hide() end,
            })
            cancel:SetPoint("BOTTOMRIGHT", -16, 14)
            input:SetScript("OnEnterPressed", add)
            input:SetScript("OnEscapePressed", function() dialog:Hide() end)
            dialog:HookScript("OnHide", function() input:ClearFocus() end)
        end)
        parent.addSoundDialog = dialog
    end
    dialog.input:SetText("")
    dialog.feedback:SetText("If you just copied the file, you may need to restart WoW.")
    dialog:Show()
    dialog.input:SetFocus()
end

local function GetAddonIconTexture(addonName)
    if not addonName or addonName == "" then
        return nil
    end

    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, icon = pcall(C_AddOns.GetAddOnMetadata, addonName, "IconTexture")
        if ok and type(icon) == "string" and icon ~= "" then
            return icon
        end
    elseif GetAddOnMetadata then
        local ok, icon = pcall(GetAddOnMetadata, addonName, "IconTexture")
        if ok and type(icon) == "string" and icon ~= "" then
            return icon
        end
    end

    return nil
end

function BLU.RefreshSoundPackUI()
    BLU:PrintDebug("[Options/Sounds] RefreshSoundPackUI called")
    -- Every tab lists sounds (the per-event dropdowns), so mark them all stale; each rebuilds when next shown.
    if BLU.InvalidateAllTabs then BLU:InvalidateAllTabs() end
    if not BLU.OptionsPanel or not BLU.OptionsPanel.contents then
        return false
    end

    local soundsContent = nil
    if type(BLU.OptionsTabs) == "table" then
        for index, tabInfo in ipairs(BLU.OptionsTabs) do
            if tabInfo and (tabInfo.text == "Sounds" or tabInfo.create == BLU.CreateSoundsPanel) then
                soundsContent = BLU.OptionsPanel.contents[index]
                break
            end
        end
    end

    if not soundsContent then
        BLU:PrintDebug("[Options/Sounds] RefreshSoundPackUI could not resolve the Sounds tab content")
        return false
    end

    if not soundsContent:IsShown() then
        return false
    end

    if not BLU.CreateSoundsPanel then
        return false
    end

    local ok, err = pcall(BLU.CreateSoundsPanel, soundsContent)
    if not ok then
        BLU:PrintDebug("Failed to rebuild Sounds tab: " .. tostring(err))
        return false
    end
    soundsContent._bluDirty = nil

    return true
end

function BLU.CreateSoundsPanel(panel)
    BLU:PrintDebug("[Options/Sounds] Creating Sounds panel")
    -- Wipe existing content
    for _, child in ipairs({panel:GetChildren()}) do
        child:Hide()
        child:SetParent(nil)
    end

    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    local pageBg = content:CreateTexture(nil, "BACKGROUND")
    pageBg:SetAllPoints()
    pageBg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))

    BLU.CreatePageHeader(content, {
        title = "Sounds",
        icon = "Interface\\Icons\\INV_Misc_Bell_01",
        description = "Installed packs and per-profile sounds",
    })
    local pageContent = content

    local installedPanel = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    installedPanel:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -56)
    installedPanel:SetPoint("TOPRIGHT", content, "TOP", -4, -56)
    installedPanel:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", 0, 0)
    installedPanel:SetBackdrop(BLU.Modules.design.Backdrops.Dark)
    installedPanel:SetBackdropColor(BLU.Color("fill", 0.06, 0.06, 0.06, 0.95))
    installedPanel:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))

    local header = BLU.Modules.design:CreateHeader(installedPanel, "Installed Sound Packs", "Interface\\Icons\\INV_Misc_Bag_10")
    header:SetPoint("TOPLEFT", 8, -8)
    header:SetPoint("TOPRIGHT", -8, -8)
    local scrollFrame = CreateFrame("ScrollFrame", nil, installedPanel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
    scrollFrame:SetPoint("BOTTOMRIGHT", -8, 8)
    scrollFrame:EnableMouseWheel(true)

    if scrollFrame.ScrollBar then
        scrollFrame.ScrollBar:Hide()
        scrollFrame.ScrollBar.Show = function() end
    end

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(284)
    scrollFrame:SetScrollChild(content)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local step = 28
        local maxScroll = math.max(0, (content:GetHeight() or 0) - self:GetHeight())
        local nextValue = current - (delta * step)
        if nextValue < 0 then
            nextValue = 0
        elseif nextValue > maxScroll then
            nextValue = maxScroll
        end
        self:SetVerticalScroll(nextValue)
    end)

    local headerNote = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    headerNote:SetPoint("TOPLEFT", 10, -2)
    headerNote:SetPoint("TOPRIGHT", -12, -2)
    headerNote:SetJustifyH("LEFT")
    headerNote:SetWordWrap(true)
    headerNote:SetTextColor(BLU.Color("text", 0.78, 0.78, 0.78))
    headerNote:SetText("BLU lists its built-in libraries, your manually added custom sounds, and any supported third-party sound packs detected from other addons.")

    local startY = -36
    local rowsPerColumn = 12
    local maxColumns = 1
    local columnXStart = 10
    local columnWidth = 244
    local columnSpacing = 0
    local rowStep = 38
    local blockSpacing = 18

    local function createPackEntry(parent, pack, x, y)
        local frame = CreateFrame("Frame", nil, parent)
        frame:SetSize(columnWidth, 36)
        frame:SetPoint("TOPLEFT", x, y)

        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetSize(24, 24)
        icon:SetPoint("LEFT", 0, 0)
        icon:SetTexture(pack.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

        local name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.name = name
        name:SetPoint("LEFT", icon, "RIGHT", 10, 5)
        name:SetTextColor(BLU.TextColor("text"))
        name:SetText(pack.name or "Unknown Pack")

        local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
        status:SetText(pack.status or "|cff00ff00Loaded|r")

        frame:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(pack.name or "Unknown Pack", 1, 1, 1)
            GameTooltip:AddLine((pack.status or "Status unavailable"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), 0.02, 0.87, 0.98, true)
            GameTooltip:AddLine("Registered sounds: " .. tostring(pack.soundCount or 0), 0.82, 0.82, 0.82, true)
            if pack.id == "wow_default_blu" then
                GameTooltip:AddLine("BLU's built-in Warcraft-style defaults.", 0.82, 0.82, 0.82, true)
            elseif pack.id == "other_games_blu" then
                GameTooltip:AddLine("BLU's built-in game sound library with low, medium, and high variants.", 0.82, 0.82, 0.82, true)
            elseif pack.id == "user_custom_sounds" then
                GameTooltip:AddLine("Sounds you added manually from the Sounds tab or slash commands.", 0.82, 0.82, 0.82, true)
            else
                GameTooltip:AddLine("Detected from a third-party addon or external media source.", 0.82, 0.82, 0.82, true)
            end
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", GameTooltip_Hide)

        return frame
    end

    local customSoundIcon = "Interface\\Icons\\INV_Misc_Note_01"
    local packRows = {
        {
            id = "wow_default_blu",
            name = "wow default-blu",
            icon = ADDON_PATH .. "media\\Textures\\icon.tga",
            status = BLU.Hex() .. "BLU defaults|r",
            soundCount = 0,
        },
        {
            id = "other_games_blu",
            name = "other games-blu",
            icon = ADDON_PATH .. "media\\Textures\\icon.tga",
            status = BLU.Hex() .. "BLU game library|r",
            soundCount = 0,
        },
        {
            id = "user_custom_sounds",
            name = "user custom sounds",
            icon = customSoundIcon,
            status = "|cffffaa00No user custom sounds loaded|r",
            soundCount = 0,
        },
    }

    local customSoundCount = 0

    local sharedMediaPacks = {}

    if BLU.SoundRegistry and BLU.SoundRegistry.GetAllSounds then
        local allSounds = BLU.SoundRegistry:GetAllSounds()
        for _, soundData in pairs(allSounds) do
            local isBluSound = soundData and (soundData.source == "BLU" or soundData.source == "BLU Built-in" or soundData.isInternal)
            local isUserCustomPack = soundData and (
                soundData.source == "UserCustom"
                or soundData.packId == "user_custom_sounds"
                or soundData.packName == "User Custom Sounds"
            )
            if isBluSound then
                if soundData.packId == "blu_default" then
                    packRows[1].soundCount = packRows[1].soundCount + 1
                else
                    packRows[2].soundCount = packRows[2].soundCount + 1
                end
            elseif isUserCustomPack then
                packRows[3].soundCount = packRows[3].soundCount + 1
                packRows[3].status = "|cff00ff00Loaded|r"
                customSoundCount = customSoundCount + 1
            elseif soundData and soundData.source == "SharedMedia" then
                local packId = soundData.packId or soundData.packName or "SharedMedia"
                local packName = soundData.packName or soundData.packId or "SharedMedia"
                if not sharedMediaPacks[packId] then
                    sharedMediaPacks[packId] = {
                        id = "sharedmedia_" .. tostring(packId),
                        name = packName,
                        icon = GetAddonIconTexture(packId) or "Interface\\Icons\\INV_Misc_Book_11",
                        status = "|cff00ff00SharedMedia loaded|r",
                        soundCount = 0,
                    }
                end
                sharedMediaPacks[packId].soundCount = sharedMediaPacks[packId].soundCount + 1
            end
        end
    end

    local sharedRows = {}
    for _, row in pairs(sharedMediaPacks) do
        table.insert(sharedRows, row)
    end
    table.sort(sharedRows, function(a, b)
        return string.lower(a.name) < string.lower(b.name)
    end)
    for _, row in ipairs(sharedRows) do
        table.insert(packRows, row)
    end

    if #sharedRows == 0 then
        table.insert(packRows, {
            id = "sharedmedia_none",
            name = "shared media packs",
            icon = "Interface\\Icons\\INV_Misc_Book_11",
            status = "|cffffaa00No SharedMedia packs loaded|r",
            soundCount = 0,
        })
    end

    for index, pack in ipairs(packRows) do
        local zeroIndex = index - 1
        local entriesPerBlock = rowsPerColumn * maxColumns
        local blockIndex = math.floor(zeroIndex / entriesPerBlock)
        local indexInBlock = zeroIndex % entriesPerBlock
        local columnIndex = math.floor(indexInBlock / rowsPerColumn)
        local rowIndex = indexInBlock % rowsPerColumn

        local xOffset = columnXStart + (columnIndex * (columnWidth + columnSpacing))
        local yOffset = startY - (rowIndex * rowStep) - (blockIndex * ((rowsPerColumn * rowStep) + blockSpacing))

        local frame = createPackEntry(content, pack, xOffset, yOffset)
        frame.name:SetText(pack.name .. " (" .. pack.soundCount .. ")")
    end

    local entriesPerBlock = rowsPerColumn * maxColumns
    local blockCount = math.max(1, math.ceil(#packRows / entriesPerBlock))
    local visibleRows = math.min(#packRows, rowsPerColumn)
    local totalHeight = math.abs(startY) + (visibleRows * rowStep)
        + ((blockCount - 1) * (rowsPerColumn * rowStep + blockSpacing)) + 4
    content:SetHeight(totalHeight)
    BLU:PrintDebug("[Options/Sounds] Rendered " .. tostring(#packRows) .. " sound pack entries")

    local managerPanel = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    managerPanel:SetPoint("TOPLEFT", pageContent, "TOP", 4, -56)
    managerPanel:SetPoint("TOPRIGHT", pageContent, "TOPRIGHT", 0, -56)
    managerPanel:SetPoint("BOTTOMRIGHT", pageContent, "BOTTOMRIGHT", 0, 0)
    managerPanel:SetBackdrop(BLU.Modules.design.Backdrops.Dark)
    managerPanel:SetBackdropColor(BLU.Color("fill", 0.06, 0.06, 0.06, 0.95))
    managerPanel:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))

    local managerHeader = BLU.Modules.design:CreateHeader(managerPanel, "User Custom Sounds", customSoundIcon)
    managerHeader:SetPoint("TOPLEFT", 8, -8)
    managerHeader:SetPoint("TOPRIGHT", -8, -8)

    local managerNote = managerPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    managerNote:SetPoint("TOPLEFT", managerHeader, "BOTTOMLEFT", 4, -8)
    managerNote:SetPoint("TOPRIGHT", managerHeader, "BOTTOMRIGHT", -4, -8)
    managerNote:SetJustifyH("LEFT")
    managerNote:SetWordWrap(true)
    managerNote:SetTextColor(BLU.Color("text", 0.78, 0.78, 0.78))
    managerNote:SetText("Add a sound to this profile, then select it on an event tab.")

    local addButton = BLU.Modules.design:CreateActionButton(
        managerPanel,
        "Add Custom Sound",
        140,
        24,
        "Add Custom Sound",
        "Enter a filename or a full Interface\\AddOns path."
    )
    addButton:SetPoint("TOPLEFT", managerNote, "BOTTOMLEFT", 0, -10)
    addButton:SetScript("OnClick", function()
        BLU:PrintDebug("[Options/Sounds] Add Custom Sound button clicked")
        GameTooltip:Hide()
        ShowAddSoundDialog(managerPanel)
    end)

    local countLabel = managerPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    countLabel:SetPoint("LEFT", addButton, "RIGHT", 10, 0)
    countLabel:SetTextColor(BLU.Color("text", 0.7, 0.7, 0.7))
    countLabel:SetText("Loaded: " .. tostring(customSoundCount))

    local listFrame = CreateFrame("ScrollFrame", nil, managerPanel, "UIPanelScrollFrameTemplate")
    listFrame:SetPoint("TOPLEFT", addButton, "BOTTOMLEFT", 0, -12)
    listFrame:SetPoint("BOTTOMRIGHT", -10, 10)
    listFrame:EnableMouseWheel(true)

    if listFrame.ScrollBar then
        listFrame.ScrollBar:Hide()
        listFrame.ScrollBar.Show = function() end
    end

    local listContent = CreateFrame("Frame", nil, listFrame)
    listContent:SetWidth(math.max(1, listFrame:GetWidth()))
    listFrame:SetScrollChild(listContent)
    listFrame:HookScript("OnSizeChanged", function(_, width)
        listContent:SetWidth(math.max(1, width))
    end)
    listFrame:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local step = 28
        local maxScroll = math.max(0, (listContent:GetHeight() or 0) - self:GetHeight())
        local nextValue = current - (delta * step)
        if nextValue < 0 then
            nextValue = 0
        elseif nextValue > maxScroll then
            nextValue = maxScroll
        end
        self:SetVerticalScroll(nextValue)
    end)

    local customEntries = {}
    local userSounds = BLU.Modules and BLU.Modules["usersounds"]
    if userSounds and userSounds.GetCustomSoundEntries then
        customEntries = userSounds:GetCustomSoundEntries()
    end

    if #customEntries == 0 then
        local emptyText = listContent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        emptyText:SetPoint("TOPLEFT", 4, -4)
        emptyText:SetPoint("RIGHT", -4, 0)
        emptyText:SetJustifyH("LEFT")
        emptyText:SetTextColor(BLU.Color("text", 0.65, 0.65, 0.65))
        emptyText:SetText("No user custom sounds are loaded.")
        listContent:SetHeight(40)
    else
        local rowHeight = 48
        for index, entry in ipairs(customEntries) do
            local row = CreateFrame("Frame", nil, listContent, "BackdropTemplate")
            row:SetPoint("TOPLEFT", 0, -((index - 1) * (rowHeight + 6)))
            row:SetPoint("TOPRIGHT", -1, -((index - 1) * (rowHeight + 6)))
            row:SetHeight(rowHeight)
            row:SetBackdrop(BLU.Modules.design.Backdrops.Solid)
            row:SetBackdropColor(BLU.Color("fill", 0.08, 0.11, 0.15, 0.90))
            row:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))

            local soundName = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            soundName:SetPoint("TOPLEFT", 8, -6)
            soundName:SetPoint("TOPRIGHT", -88, -6)
            soundName:SetJustifyH("LEFT")
            soundName:SetWordWrap(false)
            soundName:SetMaxLines(1)
            soundName:SetTextColor(BLU.TextColor("text"))
            soundName:SetText(entry.name or "Custom Sound")

            local soundPath = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            soundPath:SetPoint("TOPLEFT", soundName, "BOTTOMLEFT", 0, -2)
            soundPath:SetPoint("TOPRIGHT", soundName, "BOTTOMRIGHT", 0, -2)
            soundPath:SetJustifyH("LEFT")
            soundPath:SetWordWrap(false)
            soundPath:SetMaxLines(1)
            soundPath:SetTextColor(BLU.Color("text", 0.65, 0.65, 0.65))
            local sourceLabel = entry.source and ("  |cff777777[" .. tostring(entry.source) .. "]|r") or ""
            soundPath:SetText((entry.file or "") .. sourceLabel)
            row:EnableMouse(true)
            _G.RGXFramework:GetTooltip():Attach(row, function()
                return { title = entry.name or "Custom Sound", lines = { { text = entry.file, wrap = true } } }
            end)

            if entry.removable then
                local removeButton = BLU.Modules.design:CreateButton(row, "Remove", 68, 22)
                removeButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -11)
                removeButton:SetFrameStrata("HIGH")
                removeButton:Show()
                if removeButton.label then
                    removeButton.label:SetTextColor(BLU.Color("text", 1.0, 0.35, 0.35))
                end
                removeButton:SetScript("OnClick", function()
                    local soundsModule = BLU.Modules and BLU.Modules["usersounds"]
                    if soundsModule and soundsModule.RemoveCustomSound then
                        local ok, err = soundsModule:RemoveCustomSound(entry.file)
                        if ok then
                            BLU:Print("|cff00ccffBLU:|r Removed custom sound: " .. tostring(entry.name))
                            if BLU.RefreshSoundPackUI then
                                BLU.RefreshSoundPackUI()
                            end
                        else
                            BLU:Print("|cff00ccffBLU:|r Failed to remove custom sound: " .. tostring(err))
                        end
                    end
                end)
            else
                local loadedLabel = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                loadedLabel:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -15)
                loadedLabel:SetTextColor(BLU.Color("text", 0.36, 0.88, 0.52))
                loadedLabel:SetText("Loaded")
            end
        end

        listContent:SetHeight((#customEntries * (rowHeight + 6)) + 4)
    end
end

function Sounds:Init()
    BLU:PrintDebug("[Sounds] Sounds panel module initialized")
end

if BLU.RegisterModule then
    BLU:RegisterModule(Sounds, "sounds", "Sounds Panel")
end
