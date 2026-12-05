--=====================================================================================
-- BLU - interface/options/tabs.lua
-- Tab system for options panel
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]

-- Create tabs module
local Tabs = {}
BLU.Modules = BLU.Modules or {}
BLU.Modules["tabs"] = Tabs

-- One owner for option artwork. Catalog overrides are for missing client assets,
-- not for giving the same feature a different identity in another game.
local OPTION_ICONS = {
    general = "Interface\\Icons\\INV_Misc_Gear_08",
    profiles = "Interface\\Icons\\Ability_Marksmanship",
    sounds = "Interface\\Icons\\INV_Misc_Bell_01",
    debug = "Interface\\Icons\\INV_Misc_Gear_03",
    levelup = "Interface\\AddOns\\BLU\\media\\Textures\\levelup.tga",
    quest = "Interface\\Icons\\INV_Misc_Note_01",
    combat = "Interface\\Icons\\Ability_Warrior_Charge",
    encounter = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
    music = "Interface\\Icons\\INV_Misc_Note_05",
    achievement = "Interface\\Icons\\Achievement_Quests_Completed_08",
    battlepet = "Interface\\Icons\\INV_Pet_BattlePetTraining",
    collectibles = "Interface\\Icons\\Ability_Mount_RidingHorse",
    hardcore = "Interface\\Icons\\Spell_Shadow_AnimateDead",
    honorrank = "Interface\\Icons\\PVPCurrency-Honor-Horde",
    reputation = "Interface\\Icons\\Achievement_Reputation_01",
    loot = "Interface\\Icons\\INV_Misc_Coin_02",
    profession = "Interface\\Icons\\Trade_Blacksmithing",
    renownrank = "Interface\\Icons\\UI_MajorFaction_Centaur",
    tradingpost = "Interface\\Icons\\INV_Misc_Coin_02",
    delvecompanion = "Interface\\Icons\\INV_Misc_Map_01",
    reserved = "Interface\\Icons\\INV_Misc_QuestionMark",
}

function BLU.GetOptionIcon(key)
    local overrides = BLU.Catalog and BLU.Catalog.optionIcons
    return (overrides and overrides[key]) or OPTION_ICONS[key] or OPTION_ICONS.reserved
end

local TAB_BUTTON_WIDTH_CORE = 94
local TAB_BUTTON_WIDTH_WIDE = 100
local TAB_BUTTON_HEIGHT = 22
local TAB_SPACING = 6
local TAB_ROW_PADDING = 8
local TAB_ROW_SPACING = 3
local TAB_MANAGEMENT_WIDTH = 80
local TAB_MANAGEMENT_HEIGHT = 20
local TAB_MANAGEMENT_FIRST_COLUMN = 1
local TAB_DIVIDER_GAP = 12

-- Shared page band used by the flavor-specific panels. It carries the title,
-- icon, optional module switch and one-line description, so a page does not
-- spend a separate row on its header.
function BLU.CreatePageHeader(content, opts)
    opts = opts or {}
    local bar = CreateFrame("Frame", nil, content, "BackdropTemplate")
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(opts.height or 44)
    bar:SetBackdrop(BLU.Modules.design.Backdrops.Solid)
    bar:SetBackdropColor(BLU.Color("fill", 0.06, 0.10, 0.16, 0.95))
    bar:SetBackdropBorderColor(BLU.Color("border", 0.10, 0.20, 0.28, 1))

    local icon = bar:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture(opts.icon or "Interface\\Icons\\INV_Misc_Gear_08")

    local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetJustifyV("MIDDLE")
    title:SetText(BLU.Hex() .. (opts.title or "") .. "|r")

    local header = { bar = bar, title = title, icon = icon }

    local toggle, switchBg, switchFrame, status
    local moduleKey, loadName, legacyToggle = opts.module, opts.loadName, opts.legacyToggle
    local section = BLU.Catalog and BLU.Catalog.sectionByAlias and BLU.Catalog.sectionByAlias[moduleKey]
    if moduleKey then
        switchFrame = CreateFrame("Frame", nil, bar)
        switchFrame:SetSize(44, 20)
        switchFrame:SetPoint("RIGHT", -10, 0)

        switchBg = switchFrame:CreateTexture(nil, "BACKGROUND")
        switchBg:SetAllPoints()
        switchBg:SetTexture("Interface\\Buttons\\WHITE8x8")

        toggle = CreateFrame("Button", nil, switchFrame)
        toggle:SetSize(18, 18)
        toggle:EnableMouse(true)

        local toggleBg = toggle:CreateTexture(nil, "ARTWORK")
        toggleBg:SetAllPoints()
        toggleBg:SetTexture("Interface\\Buttons\\WHITE8x8")
        toggleBg:SetVertexColor(1, 1, 1, 1)

        status = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        status:SetPoint("RIGHT", switchFrame, "LEFT", -6, 0)

        local function IsEnabled()
            if section then return BLU:IsSectionEnabled(section.key) end
            if legacyToggle and BLU.db and BLU.db[legacyToggle] == false then return false end
            local modules = BLU.db and BLU.db.modules
            if not modules then return true end
            if modules[moduleKey] ~= nil then return modules[moduleKey] ~= false end
            if loadName and loadName ~= moduleKey and modules[loadName] ~= nil then
                return modules[loadName] ~= false
            end
            return true
        end
        local function SetState(enabled)
            if BLU.db and not section then
                BLU.db.modules = BLU.db.modules or {}
                BLU.db.modules[moduleKey] = enabled
                if loadName and loadName ~= moduleKey then BLU.db.modules[loadName] = enabled end
            end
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
        SetState(IsEnabled())

        toggle:SetScript("OnClick", function()
            if not BLU.db then return end
            local enabled = not IsEnabled()
            if section then BLU:SetSectionEnabled(section.key, enabled) end
            if legacyToggle and not section then BLU.db[legacyToggle] = enabled end
            SetState(enabled)
            local name = loadName or moduleKey
            if section then
                -- ReconcileSections owns every Forever transition; never write
                -- the physical loadName's flag for an independent child page.
            elseif enabled then
                if BLU.LoadModule then BLU:LoadModule("features", name) end
            elseif BLU.UnloadModule then
                BLU:UnloadModule(name)
            end
            if opts.onToggle then opts.onToggle(enabled) end
            _G.RGXFramework:After(0, function()
                if toggle and toggle:IsVisible() then SetState(IsEnabled()) end
            end)
        end)

        header.switchFrame, header.toggle, header.status = switchFrame, toggle, status
        header.SetEnabled = SetState
        header.IsEnabled = IsEnabled
        header.Refresh = function() SetState(IsEnabled()) end
    end

    local description = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    description:SetPoint("LEFT", title, "RIGHT", 16, 0)
    description:SetPoint("RIGHT", status or bar, status and "LEFT" or "RIGHT", status and -10 or -12, 0)
    description:SetJustifyH("RIGHT")
    description:SetJustifyV("MIDDLE")
    description:SetWordWrap(false)
    description:SetTextColor(BLU.Color("text", 0.56, 0.62, 0.70))
    description:SetText(opts.description or "")
    if not opts.description then description:Hide() end
    header.description = description

    return header
end

-- Management tabs stay in one permanent row. Feature tabs use their declared
-- four-column rows; the divider and total height come from the same layout.
local function ComputeTabLayout()
    local layout = { buttons = {}, rows = 0, hasManagement = false, hasEvents = false }
    if not BLU.OptionsTabs then return layout end

    local maxEventRow = 0
    for _, tabInfo in ipairs(BLU.OptionsTabs) do
        if not tabInfo.hidden then
            if tabInfo.section == "management" then
                layout.hasManagement = true
            else
                layout.hasEvents = true
                maxEventRow = math.max(maxEventRow, tonumber(tabInfo.row) or 1)
            end
        end
    end

    local eventTop = -10
    local managementTop = eventTop
    if layout.hasManagement then
        eventTop = eventTop - TAB_BUTTON_HEIGHT - TAB_ROW_SPACING - TAB_DIVIDER_GAP
    end

    for index, tabInfo in ipairs(BLU.OptionsTabs) do
        if not tabInfo.hidden then
            local management = tabInfo.section == "management"
            local col = tonumber(tabInfo.col) or 1
            local row = tonumber(tabInfo.row) or 1
            local x, y, width, layoutRow
            if management then
                local featureColumn = TAB_MANAGEMENT_FIRST_COLUMN + (col - 1)
                local columnLeft = TAB_ROW_PADDING + (featureColumn - 1) * (TAB_BUTTON_WIDTH_WIDE + TAB_SPACING)
                x = columnLeft + (TAB_BUTTON_WIDTH_WIDE - TAB_MANAGEMENT_WIDTH) / 2
                y = managementTop
                width = TAB_MANAGEMENT_WIDTH
                layoutRow = 1
            else
                x = TAB_ROW_PADDING + (col - 1) * (TAB_BUTTON_WIDTH_WIDE + TAB_SPACING)
                y = eventTop - (row - 1) * (TAB_BUTTON_HEIGHT + TAB_ROW_SPACING)
                width = TAB_BUTTON_WIDTH_WIDE
                layoutRow = row + (layout.hasManagement and 1 or 0)
            end
            layout.buttons[#layout.buttons + 1] = {
                index = index, x = x, y = y, width = width, row = layoutRow,
            }
        end
    end

    layout.rows = (layout.hasManagement and 1 or 0) + maxEventRow
    layout.hasDivider = layout.hasManagement and layout.hasEvents
    layout.dividerY = managementTop - TAB_MANAGEMENT_HEIGHT - 6
    return layout
end

-- Generic "coming soon" placeholder panel — used by Combat, Collectibles, Loot, and Prey
local PLACEHOLDER_CONFIG = {
    Combat = {
        icon = "Interface\\Icons\\Ability_Warrior_Charge",
        body = "Combat-related sound triggers are planned for a future update. Likely coverage includes combat milestone triggers, proc-style notifications, and high-signal event moments.",
    },
    Collectibles = {
        icon = "Interface\\Icons\\INV_Misc_Toy_07",
        body = "Collectible acquisition sounds are active for mounts, pets, toys, and transmog. Per-type sound selection is planned for a future update.",
    },
    Loot = {
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        body = "Loot-related sound triggers are planned for a future update. Likely coverage includes rare drops, boss loot, and other item acquisition events.",
    },
    Prey = {
        icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath",
        body = "Prey-system sound triggers are planned for a future update. This module will handle target-tracking and hunt-style progression events when the system is implemented.",
    },
}

local function CreateComingSoonPanel(panel, tabName)
    local cfg = PLACEHOLDER_CONFIG[tabName] or {
        icon = "Interface\\Icons\\INV_Misc_QuestionMark",
        body = "This module is planned for a future update. This placeholder tab reserves the category.",
    }

    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    local titleBar = CreateFrame("Frame", nil, content, "BackdropTemplate")
    titleBar:SetPoint("TOPLEFT", 0, 0)
    titleBar:SetPoint("RIGHT", 0, 0)
    titleBar:SetHeight(44)
    titleBar:SetBackdrop(BLU.Modules.design.Backdrops.Solid)
    titleBar:SetBackdropColor(BLU.Color("fill", 0.06, 0.10, 0.16, 0.95))
    titleBar:SetBackdropBorderColor(BLU.Color("border", 0.10, 0.20, 0.28, 1))

    local icon = titleBar:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture(cfg.icon)

    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText(BLU.Hex() .. tabName .. "|r")

    local section = BLU.Modules.design:CreateSection(content, "Coming Soon", "Interface\\Icons\\INV_Misc_Note_05")
    section:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, -10)
    section:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, -10)
    section:SetHeight(100)

    local body = section.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", 4, -4)
    body:SetPoint("RIGHT", -8, 0)
    body:SetJustifyH("LEFT")
    body:SetTextColor(BLU.Color("text", 0.82, 0.82, 0.82))
    body:SetText(cfg.body)
end

function Tabs:GetRowCount()
    local maxEventRow = 0
    local hasManagement = false
    for _, tabInfo in ipairs(BLU.OptionsTabs or {}) do
        if not tabInfo.hidden then
            if tabInfo.section == "management" then
                hasManagement = true
            else
                maxEventRow = math.max(maxEventRow, tonumber(tabInfo.row) or 1)
            end
        end
    end
    return (hasManagement and 1 or 0) + maxEventRow
end

function Tabs:GetContainerHeight()
    local hasManagement, hasEvents = false, false
    for _, tabInfo in ipairs(BLU.OptionsTabs or {}) do
        if not tabInfo.hidden then
            if tabInfo.section == "management" then hasManagement = true else hasEvents = true end
        end
    end
    local dividerGap = (hasManagement and hasEvents) and TAB_DIVIDER_GAP or 0
    local managementHeightAdjustment = hasManagement and (TAB_BUTTON_HEIGHT - TAB_MANAGEMENT_HEIGHT) or 0
    return 10 + (self:GetRowCount() * TAB_BUTTON_HEIGHT)
        + ((self:GetRowCount() - 1) * TAB_ROW_SPACING) + dividerGap + 6 - managementHeightAdjustment
end

function Tabs:SetContainer(container)
    self.container = container
end

function Tabs:RefreshLayout()
    if not self.container then return nil end
    local width = self.container:GetWidth()
    if not width or width <= 0 then return nil end

    local layout = ComputeTabLayout()
    local applied = {}
    for _, entry in ipairs(layout.buttons) do
        local button = self.buttons and self.buttons[entry.index]
        if button then
            button.tabX = entry.x
            button.tabY = entry.y
            button.tabLayoutRow = entry.row
            button.tabWidth = entry.width
            button:UpdatePosition()
            button:Show()
            applied[entry.index] = true
        end
    end
    for index, button in ipairs(self.buttons or {}) do
        if not applied[index] then button:Hide() end
    end
    if self.divider then
        if layout.hasDivider then
            self.divider:ClearAllPoints()
            self.divider:SetPoint("TOPLEFT", self.container, "TOPLEFT", TAB_ROW_PADDING, layout.dividerY)
            self.divider:SetPoint("TOPRIGHT", self.container, "TOPRIGHT", -TAB_ROW_PADDING, layout.dividerY)
            self.divider:SetHeight(1)
            self.divider:Show()
        else
            self.divider:Hide()
        end
    end
    self.layoutRows = layout.rows
    self.layoutHasDivider = layout.hasDivider
    return layout.rows
end

-- Create a tab button (alpha.3 style)
function BLU.CreateTabButton(parent, text, index, row, col, panel, icon)
    local buttonName = "BLUTab" .. tostring(index) .. text:gsub("%W", "")
    local button = CreateFrame("Button", buttonName, parent)
    button:SetSize(TAB_BUTTON_WIDTH_CORE, TAB_BUTTON_HEIGHT)
    button.tabRow = row
    button.tabCol = col
    button.isManagement = BLU.OptionsTabs and BLU.OptionsTabs[index]
        and BLU.OptionsTabs[index].section == "management" or false
    button.isPlaceholder = false

    local function legacyPosition(self)
        local width = self.isManagement and TAB_MANAGEMENT_WIDTH or TAB_BUTTON_WIDTH_WIDE
        local featureColumn = self.isManagement
            and (TAB_MANAGEMENT_FIRST_COLUMN + self.tabCol - 1) or self.tabCol
        local columnLeft = TAB_ROW_PADDING + (featureColumn - 1) * (TAB_BUTTON_WIDTH_WIDE + TAB_SPACING)
        local x = columnLeft + (self.isManagement and (TAB_BUTTON_WIDTH_WIDE - width) / 2 or 0)
        return x, width
    end

    function button:UpdatePosition()
        local xOffset, width
        if self.tabX ~= nil then
            xOffset, width = self.tabX, (self.tabWidth or TAB_BUTTON_WIDTH_CORE)
        else
            xOffset, width = legacyPosition(self)
        end
        local layoutRow = self.tabLayoutRow or self.tabRow or 1
        local yOffset = self.tabY or (-10 - (layoutRow - 1) * (TAB_BUTTON_HEIGHT + TAB_ROW_SPACING))
        self:SetWidth(width)
        self:SetHeight(self.isManagement and TAB_MANAGEMENT_HEIGHT or TAB_BUTTON_HEIGHT)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", xOffset, yOffset)
    end

    button:UpdatePosition()
    button:HookScript("OnShow", function(self) self:UpdatePosition() end)

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(BLU.Color("fill", 0.08, 0.11, 0.15, 0.90))
    button.bg = bg

    local border = CreateFrame("Frame", nil, button, "BackdropTemplate")
    border:SetAllPoints()
    border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    border:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
    button.border = border

    -- Management may use the framework's themed tab skin. Feature tabs always
    -- retain the approved cut-corner panel art and complete state outlines.
    do
        local framework = _G.RGXFramework
        local D = framework and framework:GetDesign()
        local UIfw = _G.RGXUI
        if button.isManagement and D and D.IsThemeOverride and D:IsThemeOverride() and UIfw and UIfw.SkinTab and UIfw.PaintTab then
            bg:Hide()
            border:Hide()
            UIfw:SkinTab(button)
            button._fwTab = true
        elseif not button.isManagement and D and D.WithStyle and D.ApplyPanel then
            bg:Hide()
            border:Hide()
            D:WithStyle("forever", function()
                D:ApplyPanel(button, { radius = 8, color = "surface", borderColor = "border", line = false })
            end)
            button.bg = {
                SetColorTexture = function(_, r, g, b, a) button:SetPanelColor({r, g, b}, nil, a) end,
            }
            button.border = {
                SetBackdropBorderColor = function(_, r, g, b) button:SetPanelColor(nil, {r, g, b}) end,
            }
        end
    end

    local buttonText = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if icon then
        local iconTexture = button:CreateTexture(nil, "ARTWORK")
        iconTexture:SetSize(14, 14)
        iconTexture:SetPoint("LEFT", 6, 0)
        iconTexture:SetTexture(icon)
        button.icon = iconTexture

        buttonText:SetPoint("LEFT", iconTexture, "RIGHT", 4, 0)
        buttonText:SetPoint("RIGHT", -4, 0)
        buttonText:SetJustifyH("LEFT")
    else
        buttonText:SetPoint("CENTER", 0, 0)
    end
    buttonText:SetText(text)
    buttonText:SetTextColor(BLU.Color("text", 0.8, 0.8, 0.8, 1))
    button.text = buttonText

    button:SetScript("OnClick", function(self)
        BLU:PrintDebug("[Tabs] Clicked tab '" .. tostring(text) .. "' (" .. tostring(self.tabIndex) .. ")")
        panel:SelectTab(self.tabIndex)
    end)

    button:SetScript("OnEnter", function(self)
        BLU:PrintDebug("[Tabs] Hover enter on tab '" .. tostring(text) .. "'")
        if self.greyed or self.isPlaceholder then return end
        if not self.isActive then
            self.border:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
            self.text:SetTextColor(unpack(BLU.Modules.design.Colors.Primary))
        end
    end)

    button:SetScript("OnLeave", function(self)
        BLU:PrintDebug("[Tabs] Hover leave on tab '" .. tostring(text) .. "'")
        if self.greyed or self.isPlaceholder then return end
        if not self.isActive then
            self.border:SetBackdropBorderColor(BLU.Color("border", 0.3, 0.3, 0.3, 1))
            self.text:SetTextColor(BLU.Color("text", 0.7, 0.7, 0.7, 1))
        end
    end)

    button.tabIndex = index

    function button:SetActive(active)
        self.isActive = active
        if self.isPlaceholder then
            if active then
                self.bg:SetColorTexture(BLU.Color("fill", 0.07, 0.08, 0.10, 0.90))
                self.text:SetTextColor(BLU.Color("text", 0.65, 0.72, 0.78, 1))
                self.border:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
            else
                self.bg:SetColorTexture(BLU.Color("fill", 0.05, 0.06, 0.08, 0.55))
                self.text:SetTextColor(BLU.Color("text", 0.42, 0.48, 0.52, 1))
                self.border:SetBackdropBorderColor(BLU.Color("border", 0.10, 0.14, 0.18, 1))
            end
            if self.icon then
                self.icon:SetDesaturated(true)
                self.icon:SetAlpha(active and 0.75 or 0.45)
            end
            return
        end
        if active then
            self.bg:SetColorTexture(BLU.Color("fill", 0.11, 0.18, 0.24, 1))
            self.text:SetTextColor(unpack(BLU.Modules.design.Colors.Primary))
            self.border:SetBackdropBorderColor(unpack(BLU.Modules.design.Colors.Primary))
            if self.icon then
                self.icon:SetDesaturated(false)
                self.icon:SetAlpha(1)
            end
        else
            self.bg:SetColorTexture(BLU.Color("fill", 0.08, 0.11, 0.15, 0.90))
            self.text:SetTextColor(BLU.Color("text", 0.7, 0.7, 0.7, 1))
            self.border:SetBackdropBorderColor(BLU.Color("border", 0.14, 0.20, 0.28, 1))
            if self.icon then
                self.icon:SetDesaturated(false)
                self.icon:SetAlpha(0.95)
            end
        end
    end

    function button:SetPlaceholder(placeholder)
        self.isPlaceholder = placeholder == true
        self:SetEnabled(true)
        self:SetActive(false)
    end

    if button._fwTab then
        local UIfw = _G.RGXUI
        local function Primary()
            local design = BLU.Modules and BLU.Modules.design
            return design and design.Colors and design.Colors.Primary
        end
        button:SetScript("OnEnter", function(self)
            if not self.isActive then UIfw:PaintTab(self, "hover", Primary()) end
        end)
        button:SetScript("OnLeave", function(self)
            if not self.isActive then UIfw:PaintTab(self, "idle") end
        end)
        function button:SetActive(active)
            self.isActive = active
            UIfw:PaintTab(self, active and "active" or "idle", Primary())
            if self.text then self.text:SetAlpha((self.isPlaceholder and not active) and 0.6 or 1) end
            if self.icon then
                self.icon:SetDesaturated(self.isPlaceholder and true or false)
                self.icon:SetAlpha(active and 1 or 0.9)
            end
        end
        button:SetActive(false)
    end
    return button
end

function Tabs:Init()
    BLU:PrintDebug("[Tabs] Initializing tab system (alpha.3 style)")
    
    -- Tab configuration - defined here so panel creation functions are available
    -- Helpers for coming-soon panels so each tab gets the same styled placeholder
    local function combatPanel(p)
        if BLU.CreateCombatPanel then
            BLU.CreateCombatPanel(p)
        else
            CreateComingSoonPanel(p, "Combat")
        end
    end

    local function lootPanel(p) CreateComingSoonPanel(p, "Loot") end
    local function preyPanel(p) CreateComingSoonPanel(p, "Prey") end
    BLU.OptionsTabs = {
        -- Management
        {text = "General",      create = BLU.CreateGeneralPanel,   row = 1, col = 1, section = "management", icon = BLU.GetOptionIcon("general")},
        {text = "Profiles",     create = BLU.CreateProfilesPanel,  row = 1, col = 2, section = "management", icon = BLU.GetOptionIcon("profiles")},
        {text = "Sounds",       create = BLU.CreateSoundsPanel,    row = 1, col = 3, section = "management", icon = BLU.GetOptionIcon("sounds")},
        {text = "Debug",        create = BLU.CreateDebugPanel,     row = 1, col = 4, section = "management", icon = BLU.GetOptionIcon("debug")},
        -- Feature row 1
        {text = "Level Up",     eventType = "levelup",             row = 1, col = 1, feature = "levelup", icon = BLU.GetOptionIcon("levelup")},
        {text = "Quest",        eventType = "quest",               row = 1, col = 2, feature = "quest", icon = BLU.GetOptionIcon("quest")},
        {text = "Reputation",   eventType = "reputation",          row = 1, col = 3, feature = "reputation", icon = BLU.GetOptionIcon("reputation")},
        {text = "Renown",       eventType = "renownrank",          row = 1, col = 4, feature = "renownrank", icon = BLU.GetOptionIcon("renownrank")},
        {text = "Combat", create = combatPanel, row = 2, col = 1, feature = "combat", icon = BLU.GetOptionIcon("combat")},
        {text = "Bosses", create = BLU.CreateCombatPagePanel, pageKind = "encounters", row = 2, col = 2, feature = "encounter", icon = BLU.GetOptionIcon("encounter")},
        {text = "Honor", eventType = "honorrank", row = 2, col = 3, feature = "honorrank", icon = BLU.GetOptionIcon("honorrank")},
        {text = "Delve", eventType = "delvecompanion", row = 2, col = 4, feature = "delvecompanion", icon = BLU.GetOptionIcon("delvecompanion")},
        -- Feature row 3
        {text = "Achievement",  eventType = "achievement",         row = 3, col = 1, feature = "achievement", icon = BLU.GetOptionIcon("achievement")},
        {text = "Battle Pets",  eventType = "battlepet",           row = 3, col = 2, feature = "battlepet", icon = BLU.GetOptionIcon("battlepet")},
        {text = "Collections", eventType = "collectibles", row = 3, col = 3, feature = "collectibles", icon = BLU.GetOptionIcon("collectibles")},
        {text = "Housing",      create = BLU.CreateHousingPanel,   row = 3, col = 4, feature = "housing", icon = "Interface\\Icons\\Trade_Blacksmithing"},
        {text = "Loot", create = lootPanel, row = 4, col = 1, feature = "loot", icon = BLU.GetOptionIcon("loot")},
        {text = "Prey", create = preyPanel, row = 4, col = 2, feature = "prey", icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath"},
        {text = "Trading Post", eventType = "tradingpost", row = 4, col = 3, feature = "tradingpost", icon = BLU.GetOptionIcon("tradingpost")},
        {text = "Music", create = BLU.CreateCombatPagePanel, pageKind = "music", row = 4, col = 4, feature = "music", icon = BLU.GetOptionIcon("music")},
    }
    
    BLU:PrintDebug("[Tabs] Registered " .. #BLU.OptionsTabs .. " tabs")
end

-- Register module
if BLU.RegisterModule then
    BLU:RegisterModule(Tabs, "tabs", "Tab System")
end
