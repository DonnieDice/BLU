--=====================================================================================
-- BLU - interface/options/main.lua
-- Main options panel logic
--=====================================================================================

local addonName = ...
local ADDON_PATH = "Interface\\AddOns\\" .. addonName .. "\\"
local BLU = _G["BLU"]
local Tabs = BLU.Modules and BLU.Modules["tabs"]

-- Layout Constants
local TAB_BUTTON_WIDTH_CORE = 94

-- Create options module
local Options = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["options"] = Options

-- Keep this synchronized with BLU.toc and the top of docs/CHANGES.md.
local CURRENT_CHANGELOG_VERSION = "v9.0.0"
local CURRENT_CHANGELOG = "• " .. table.concat({
    "Consolidation candidate: Retail, Forever and Classic share the BLU namespace, BLUDB and /blu while keeping per-flavor catalogs and packages.",
    "Approved Forever navigation: management buttons, cut-corner feature buttons, compact sound selectors, profile presets and combat paging.",
    "One-way legacy settings adoption preserves the old SavedVariables tables and never overwrites an existing canonical profile.",
    "Unreleased candidate. In-game visual, migration and trigger validation remain release gates.",
}, "\n\n• ")

function Options:ShowCurrentChangelog()
    local UI = _G.RGXFramework and _G.RGXFramework:GetUI()
    if not UI then return end
    local dialog = self.changelogDialog
    if not dialog then
        dialog = UI:CreateConfigDialog(UIParent, {
            name = "BLUCurrentChangelogDialog",
            title = "",
            width = 620,
            height = 260,
        })
        dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        local notes = UI:CreateLabel(dialog, {
            text = CURRENT_CHANGELOG,
            width = 588,
            color = "normal",
        })
        notes:SetPoint("TOPLEFT", dialog, "TOPLEFT", 16, -52)
        notes:SetJustifyV("TOP")
        dialog.changelogText = notes
        if type(UISpecialFrames) == "table" then
            local listed = false
            for _, name in ipairs(UISpecialFrames) do
                if name == "BLUCurrentChangelogDialog" then listed = true break end
            end
            if not listed then table.insert(UISpecialFrames, "BLUCurrentChangelogDialog") end
        end
        self.changelogDialog = dialog
    end
    dialog.titleText:SetText("BLU " .. CURRENT_CHANGELOG_VERSION .. " — Changelog")
    dialog:Show()
    if dialog.Raise then dialog:Raise() end
    return dialog
end

local function GetAddOnMetadataSafe(addonName, key)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, value = pcall(C_AddOns.GetAddOnMetadata, addonName, key)
        return ok and value or nil
    elseif GetAddOnMetadata then
        local ok, value = pcall(GetAddOnMetadata, addonName, key)
        return ok and value or nil
    end
    return nil
end

local function CreateOptionsHeader(parent, opts)
    local UI = _G.RGXFramework and _G.RGXFramework:GetUI()
    if UI and type(UI.CreateAddonHeader) == "function" then
        return UI:CreateAddonHeader(parent, opts)
    end

    -- Released Frameworks do not all expose CreateAddonHeader. Keep the
    -- established BLU header as a compatibility path instead of failing the
    -- entire login bootstrap while constructing the options panel.
    local header = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    header:SetHeight(64)
    header:SetPoint("TOPLEFT", 8, -8)
    header:SetPoint("TOPRIGHT", -8, -8)
    header:SetBackdrop(BLU.Modules.design.Backdrops.Dark)
    header:SetBackdropColor(BLU.Color("fill", 0.07, 0.10, 0.14, 0.95))
    header:SetBackdropBorderColor(BLU.Color("border", 0.12, 0.22, 0.30, 1))

    local accent = header:CreateTexture(nil, "ARTWORK")
    accent:SetHeight(2)
    accent:SetPoint("BOTTOMLEFT", 8, 0)
    accent:SetPoint("BOTTOMRIGHT", -8, 0)
    accent:SetColorTexture(unpack(BLU.Modules.design.Colors.Primary))

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(42, 42)
    logo:SetPoint("LEFT", header, "TOPLEFT", 11, -30)
    logo:SetTexture(opts.icon)

    local leftX, rightX = 62, -14
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", header, "TOPLEFT", leftX, -16)
    title:SetJustifyV("MIDDLE")
    title:SetText(opts.title)

    local subtitle = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subtitle:SetPoint("LEFT", header, "TOPLEFT", leftX, -30)
    subtitle:SetJustifyV("MIDDLE")
    subtitle:SetText(opts.subtitle)
    subtitle:SetTextColor(BLU.Color("text", 0.7, 0.7, 0.7))

    local discord = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    discord:SetPoint("LEFT", header, "TOPLEFT", leftX, -44)
    discord:SetJustifyV("MIDDLE")
    discord:SetText("|cff7289daDiscord:|r |cffffd700discord.gg/N7kdKAHVVF|r")
    discord:SetTextColor(BLU.Color("text", 0.85, 0.85, 0.85))

    local versionText = opts.version or ""
    if versionText ~= "" and not versionText:match("^v") then versionText = "v" .. versionText end
    local version = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    version:SetPoint("RIGHT", header, "TOPRIGHT", rightX, -16)
    version:SetJustifyV("MIDDLE")
    version:SetJustifyH("RIGHT")
    version:SetText(versionText)
    version:SetTextColor(unpack(BLU.Modules.design.Colors.Primary))
    if type(opts.onVersionClick) == "function" then
        local button = CreateFrame("Button", nil, header)
        button:SetAllPoints(version)
        button:SetScript("OnClick", function() opts.onVersionClick(opts.version, header) end)
        header.versionButton = button
    end

    local author = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    author:SetPoint("RIGHT", header, "TOPRIGHT", rightX, -30)
    author:SetJustifyV("MIDDLE")
    author:SetJustifyH("RIGHT")
    author:SetText("by " .. tostring(opts.author or "DonnieDice"))
    author:SetTextColor(BLU.Color("text", 0.7, 0.7, 0.7))

    local branding = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    branding:SetPoint("RIGHT", header, "TOPRIGHT", rightX, -44)
    branding:SetJustifyH("RIGHT")
    branding:SetJustifyV("MIDDLE")
    branding:SetText("|cff8b4b5cRGX|r |cffffd700Mods|r")
    return header
end

local OPTIONS_PANEL_NAME = "Better Level-Up!"
local OPTIONS_LIST_STYLED_NAME = "|T" .. ADDON_PATH .. "media\\Textures\\icon:16:16:0:0|t " .. BLU.Hex() .. "B|r|cffffffffetter " .. BLU.Hex() .. "L|r|cffffffffevel-" .. BLU.Hex() .. "U|r|cffffffffp" .. BLU.Hex() .. "!|r"

function Options:ResolveOptionsCategoryID()
    BLU:PrintDebug("[Options] ResolveOptionsCategoryID called")
    if type(BLU.OptionsCategoryID) == "number" then
        return BLU.OptionsCategoryID
    end

    local category = BLU.OptionsCategory
    if Settings and Settings.GetCategory and BLU.OptionsPanel then
        local settingsCategory = Settings.GetCategory(BLU.OptionsPanel.settingsCategoryName or BLU.OptionsPanel.name)
        if not settingsCategory then
            settingsCategory = Settings.GetCategory(BLU.OptionsPanel.name)
        end
        if settingsCategory then
            category = settingsCategory
        end
    end
    if not category then
        return nil
    end

    local categoryID = nil
    if type(category.GetID) == "function" then
        categoryID = category:GetID()
    else
        categoryID = category.ID
    end

    if type(categoryID) ~= "number" and type(category.GetOrder) == "function" then
        local repairedID = category:GetOrder()
        if type(repairedID) == "number" then
            categoryID = repairedID
        end
    end

    if type(categoryID) == "number" then
        BLU.OptionsCategoryID = categoryID
        return categoryID
    end

    return nil
end

-- Create main options panel
function Options:CreateOptionsPanel()
    BLU:PrintDebug("Creating new options panel...")

    if not BLU.db then
        BLU:PrintError("Cannot create options panel: Database not available")
        return nil
    end

    local panel = CreateFrame("Frame", "BLUOptionsPanel", UIParent, "BackdropTemplate")
    panel.name = OPTIONS_PANEL_NAME
    panel.settingsCategoryName = OPTIONS_LIST_STYLED_NAME
    BLU.OptionsPanel = panel

    -- Everything inside the panel is built into one container, in BLU's brand (its own colours, or the framework's
    -- while the beta global theme override is on). The panel registered with the game settings stays; on a theme
    -- change the container is built again in the new colours and the open tab is kept.
    local function BuildBody()
        local container = CreateFrame("Frame", nil, panel, "BackdropTemplate")
        container:SetPoint("TOPLEFT", 0, 0)
        container:SetPoint("BOTTOMRIGHT", 0, 0)
        container:SetBackdrop(BLU.Modules.design.Backdrops.Dark)
        container:SetBackdropColor(BLU.Color("fill", 0.05, 0.07, 0.10, 0.95))
        container:SetBackdropBorderColor(BLU.Color("border", 0.10, 0.18, 0.24, 1))

        local metadataVersion = GetAddOnMetadataSafe(addonName, "Version") or BLU.version or CURRENT_CHANGELOG_VERSION
        local header = CreateOptionsHeader(container, {
            addonName = addonName,
            title = BLU.Hex() .. "B|r|cffffffffetter " .. BLU.Hex() .. "L|r|cffffffffevel-" .. BLU.Hex() .. "U|r|cffffffffp" .. BLU.Hex() .. "!|r",
            subtitle = "Iconic game sounds for World of Warcraft events",
            icon = ADDON_PATH .. "media\\Textures\\icon.tga",
            version = metadataVersion,
            author = "DonnieDice",
            contactEmail = "donniedice@protonmail.com",
            onVersionClick = function() Options:ShowCurrentChangelog() end,
        })
        header:HookScript("OnHide", function()
            if Options.changelogDialog then Options.changelogDialog:Hide() end
        end)

        local tabContainer = CreateFrame("Frame", nil, container)
        tabContainer:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
        tabContainer:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -6)
        if Tabs and Tabs.SetContainer then Tabs:SetContainer(tabContainer) end
        local tabContainerHeight = (Tabs and Tabs.GetContainerHeight and Tabs:GetContainerHeight()) or 62
        tabContainer:SetHeight(tabContainerHeight)

        local tabBg = tabContainer:CreateTexture(nil, "BACKGROUND")
        tabBg:SetAllPoints()
        tabBg:SetColorTexture(BLU.Color("fill", 0.03, 0.03, 0.03, 0.6))

        -- Tabs render directly on the strip; the divider separates management
        -- from the feature grid and follows the live tab specification.
        local leftTabGroup = CreateFrame("Frame", nil, tabContainer)
        leftTabGroup:SetPoint("TOPLEFT", tabContainer, "TOPLEFT", 5, -4)
        leftTabGroup:SetSize(100, tabContainerHeight - 8)
        leftTabGroup:Hide()

        local leftSeparator = tabContainer:CreateTexture(nil, "OVERLAY")
        leftSeparator:SetHeight(1)
        leftSeparator:SetColorTexture(BLU.Color("fill", 0.25, 0.32, 0.40, 0.9))
        if Tabs then Tabs.divider = leftSeparator end

        local function RefreshTabStripLayout()
            if not (Tabs and Tabs.RefreshLayout) then return end
            local rows = Tabs:RefreshLayout()
            if rows and Tabs.GetContainerHeight then
                local newHeight = Tabs:GetContainerHeight()
                if newHeight ~= tabContainerHeight then
                    tabContainerHeight = newHeight
                    tabContainer:SetHeight(newHeight)
                    leftTabGroup:SetSize(100, newHeight - 8)
                end
            end
        end
        tabContainer:HookScript("OnSizeChanged", RefreshTabStripLayout)

        panel.tabs = {}
        panel.contents = {}

        local tabs = BLU.OptionsTabs
        if not tabs then
            BLU:PrintError("BLU.OptionsTabs not defined")
            return container
        end

        for i, tabInfo in ipairs(tabs) do
            BLU:PrintDebug("[Options] Creating tab content for '" .. tostring(tabInfo.text) .. "'")
            local tab = BLU.CreateTabButton(tabContainer, tabInfo.text, i, tabInfo.row, tabInfo.col, panel, tabInfo.icon)
            if Tabs then
                Tabs.buttons = Tabs.buttons or {}
                Tabs.buttons[i] = tab
            end
            if tabInfo.hidden or tabInfo.placeholder then tab:Hide() end
            if tabInfo.greyed then tab.greyed = true tab:Disable() end
            panel.tabs[i] = tab

            local content = CreateFrame("Frame", nil, container, "BackdropTemplate")
            content:SetPoint("TOPLEFT", tabContainer, "BOTTOMLEFT", 1, -6)
            content:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -7, 8)
            content:SetBackdrop(BLU.Modules.design.Backdrops.Dark)
            content:SetBackdropColor(BLU.Color("fill", 0.06, 0.06, 0.06, 0.95))
            content:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
            content:Hide()

            if tabInfo.create then
                local success, err = pcall(tabInfo.create, content, tabInfo)
                if not success then BLU:PrintError("Error creating content for " .. tabInfo.text .. ": " .. tostring(err)) end
            elseif tabInfo.eventType then
                local success, err = pcall(BLU.CreateEventSoundPanel, content, tabInfo.eventType, tabInfo.text)
                if not success then BLU:PrintError("Error creating event panel for " .. tabInfo.text .. ": " .. tostring(err)) end
            elseif tabInfo.placeholder then
                local placeholderMessage = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                placeholderMessage:SetPoint("TOPLEFT", 18, -18)
                placeholderMessage:SetText("|cff778899Reserved for a future options panel.|r")
                placeholderMessage:SetJustifyH("LEFT")
            end
            panel.contents[i] = content
        end

        RefreshTabStripLayout()

        -- Destroy all child frames/regions on a content panel so a clean rebuild won't stack widgets.
        local function ClearTabContent(content)
            for _, child in ipairs({content:GetChildren()}) do
                child:Hide()
                child:SetParent(nil)
            end
            -- Also clear any textures/fontstrings created directly on the frame
            for _, region in ipairs({content:GetRegions()}) do
                region:Hide()
            end
            -- Reset Refresh so a stale closure from the previous build doesn't fire
            content.Refresh = nil
        end

        local function RebuildTab(content, tabInfo)
            ClearTabContent(content)
            content._bluDirty = nil
            if tabInfo.create then
                local ok, err = pcall(tabInfo.create, content, tabInfo)
                if not ok then BLU:PrintError("Tab rebuild error: " .. tostring(err)) end
            elseif tabInfo.eventType then
                local ok, err = pcall(BLU.CreateEventSoundPanel, content, tabInfo.eventType, tabInfo.text)
                if not ok then BLU:PrintError("Tab rebuild error: " .. tostring(err)) end
            end
        end

        function panel:SelectTab(index)
            self._activeTab = index
            BLU:PrintDebug("[Options] Selecting tab index " .. tostring(index))
            for i, tab in ipairs(self.tabs) do
                if self.tabs[i] and self.contents[i] then
                    self.tabs[i]:SetActive(i == index)
                    self.contents[i]:SetShown(i == index)
                    if i == index then
                        local content = self.contents[i]
                        local tabInfo = BLU.OptionsTabs and BLU.OptionsTabs[i]
                        if content._bluDirty and tabInfo then
                            RebuildTab(content, tabInfo)
                        elseif type(content.Refresh) == "function" then
                            local ok, err = pcall(content.Refresh, content)
                            if not ok then BLU:PrintError("Tab refresh error: " .. tostring(err)) end
                        end
                    end
                end
            end
        end

        if #panel.tabs > 0 then
            panel:SelectTab(1)
        end

        -- Mark all tab content frames dirty so each will do a full rebuild on next view.
        function BLU:InvalidateAllTabs()
            if not panel or not panel.contents then return end
            for _, content in ipairs(panel.contents) do
                content._bluDirty = true
            end
        end

        -- Rebuild every visible dirty tab; call Refresh on visible non-dirty tabs.
        function BLU:RefreshOptions()
            if not panel or not panel.contents then return end
            for i, content in ipairs(panel.contents) do
                if content:IsShown() then
                    local tabInfo = BLU.OptionsTabs and BLU.OptionsTabs[i]
                    if content._bluDirty and tabInfo then
                        RebuildTab(content, tabInfo)
                    elseif type(content.Refresh) == "function" then
                        local ok, err = pcall(content.Refresh, content)
                        if not ok then
                            BLU:PrintDebug("RefreshOptions error: " .. tostring(err))
                        end
                    end
                end
            end
        end
        return container
    end
    local Design = BLU.Modules.design
    panel._body = Design and Design.Build and Design:Build(BuildBody) or BuildBody()
    function BLU:RebuildOptionsBody()
        if not panel._body then return end
        local active = panel._activeTab or 1
        panel._body:Hide()
        panel._body = Design and Design.Build and Design:Build(BuildBody) or BuildBody()
        if panel.SelectTab and panel.tabs and panel.tabs[active] then panel:SelectTab(active) end
    end

    local category
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.settingsCategoryName or panel.name)
        Settings.RegisterAddOnCategory(category)
        BLU.OptionsCategory = category
        self:ResolveOptionsCategoryID()
    else
        panel.name = panel.settingsCategoryName or panel.name
        InterfaceOptions_AddCategory(panel)
        BLU.OptionsCategory = panel
    end

    return panel
end

-- Open options
function Options:OpenOptions()
    BLU:PrintDebug("[Options] OpenOptions called")
    if not BLU.db then
        BLU:Print("Database not ready. Please wait a moment and try again.")
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        BLU:PrintDebug("[Options] OpenOptions blocked by combat lockdown")
        if not BLU._queuedOpenOptions then
            BLU._queuedOpenOptions = true
            BLU:Print("|cff00ccffBLU:|r Options cannot be opened in combat. Queued to open after combat.")
            local RGX = _G.RGXFramework
            if RGX and RGX.QueueForCombat then
                RGX:QueueForCombat(function()
                    BLU._queuedOpenOptions = nil
                    if BLU.OpenOptions then
                        BLU:OpenOptions()
                    end
                    return true
                end)
            else
                BLU._queuedOpenOptions = nil
            end
        else
            BLU:PrintDebug("[Options] OpenOptions already queued for after combat")
        end
        return
    end

    if not BLU.OptionsPanel then
        BLU:PrintDebug("[Options] Options panel missing, creating now")
        self:CreateOptionsPanel()
    end

    if not BLU.OptionsCategory then
        BLU:Print("Options panel not properly registered.")
        return
    end

    local opened = false
    local categoryID = self:ResolveOptionsCategoryID()

    if Settings and Settings.OpenToCategory and categoryID then
        local ok, result = pcall(function()
            if securecall then
                -- Use string name as fallback if ID is not a number
                local target = type(categoryID) == "number" and categoryID or (BLU.OptionsPanel and (BLU.OptionsPanel.settingsCategoryName or BLU.OptionsPanel.name))
                if target then
                    return securecall(Settings.OpenToCategory, target)
                end
            end
            return Settings.OpenToCategory(categoryID)
        end)
        opened = ok and result ~= nil
    end

    -- Avoid calling C_SettingsUtil.OpenSettingsPanel directly because it can be blocked for addons.
    if not opened and SettingsPanel and SettingsPanel.OpenToCategory and type(categoryID) == "number" then
        local ok, result = pcall(function()
            if securecall then
                return securecall(SettingsPanel.OpenToCategory, SettingsPanel, categoryID)
            end
            return SettingsPanel.OpenToCategory(SettingsPanel, categoryID)
        end)
        opened = ok and result ~= nil
    end

    if not opened and Settings and Settings.OpenToCategory and BLU.OptionsPanel then
        local categoryName = BLU.OptionsPanel.settingsCategoryName or BLU.OptionsPanel.name
        if categoryName then
            local ok, result = pcall(function()
                if securecall then
                    return securecall(Settings.OpenToCategory, categoryName)
                end
                return Settings.OpenToCategory(categoryName)
            end)
            opened = ok and result ~= nil
        end
    end

    if not opened and InterfaceOptionsFrame_OpenToCategory and BLU.OptionsPanel then
        local okFirst = pcall(InterfaceOptionsFrame_OpenToCategory, BLU.OptionsPanel)
        local okSecond = pcall(InterfaceOptionsFrame_OpenToCategory, BLU.OptionsPanel)
        opened = okFirst or okSecond
    end

    if not opened then
        if SettingsPanel then
            SettingsPanel:Show()
            opened = true
        elseif InterfaceOptionsFrame then
            InterfaceOptionsFrame:Show()
            opened = true
        end
    end

    if not opened then
        BLU:Print("Unable to open options panel")
    else
        BLU:PrintDebug("[Options] Options panel opened successfully")
    end
end

function Options:Init()
    BLU:PrintDebug("Options:Init() called, registering OpenOptions.")
    BLU.CreateOptionsPanel = function()
        return self:CreateOptionsPanel()
    end
    BLU.OpenOptions = function()
        return self:OpenOptions()
    end
end

function Options:Cleanup()
    BLU:PrintDebug("[Options] Cleanup called")
end

if BLU.RegisterModule then
    BLU:RegisterModule(Options, "options", "Options Interface")
end
