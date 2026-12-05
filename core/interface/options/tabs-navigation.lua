--=====================================================================================
-- BLU - Shared navigation styling and geometry for all client layouts.
--=====================================================================================

local BLU = _G["BLU"]
local Tabs = BLU.Modules.tabs

local NAV_HEIGHT, NAV_TOP, NAV_LEFT, NAV_RIGHT = 103, 10, 11, 17

local function GetFeatureRows()
    local rows = 1
    for _, tab in ipairs(BLU.OptionsTabs or {}) do
        if tab.feature and not tab.hidden and not tab.placeholder then
            rows = math.max(rows, tab.row)
        end
    end
    return rows
end

local function GetBlockHeight(rows)
    return NAV_HEIGHT + math.max(0, rows - 3) * 24
end

local function PaintNavigation(button)
    local active = button.isActive
    local hover = button.navigationHover
    local design = BLU.Modules.design
    local themed = design and design:IsOverride()
    local r, g, b = 34/255, 211/255, 238/255
    if themed then r, g, b = BLU.TextColor("primary") end
    if active then
        button.bg:SetColorTexture(BLU.Color("fill", 14/255, 58/255, 69/255, 1))
        if themed then
            button.label:SetTextColor(r, g, b, 1)
        else
            button.label:SetTextColor(103/255, 232/255, 249/255, 1)
        end
    else
        button.bg:SetColorTexture(BLU.Color("fill", 19/255, 27/255, 37/255,
            button.segmented and not hover and 0 or 1))
        button.label:SetTextColor(BLU.Color("text", 201/255, 209/255, 217/255, 1))
    end
    if active or hover then
        button.border:SetBackdropBorderColor(r, g, b, 1)
    else
        button.border:SetBackdropBorderColor(BLU.Color("border", 43/255, 57/255, 75/255, 1))
    end
    if button.underline then
        button.underline:SetColorTexture(r, g, b, 1)
        button.underline:SetShown(active == true)
    end
end

local function CreateSquareButton(parent, text, onClick, tooltip)
    local button
    _G.RGXFramework:GetDesign():WithStyle("framework", function()
        button = _G.RGXFramework:GetUI():CreateButton(parent, {
            text = text, width = 112, height = 24,
            tooltip = text, tooltipBody = tooltip, onClick = onClick,
        })
    end)
    local font, _, flags = button.label:GetFont()
    button.label:SetFont(font, 11, flags)
    button.label:SetWordWrap(false)
    button.label:SetMaxLines(1)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 6, 0)
    button.label:SetPoint("RIGHT", -6, 0)
    button:HookScript("OnEnter", function(self)
        self.navigationHover = true
        PaintNavigation(self)
    end)
    button:HookScript("OnLeave", function(self)
        self.navigationHover = false
        PaintNavigation(self)
    end)
    function button:SetActive(active)
        self.isActive = active == true
        PaintNavigation(self)
    end
    button:SetActive(false)
    return button
end

function Tabs:ComputeNavigationLayout(width)
    local available = math.max(1, width - NAV_LEFT - NAV_RIGHT)
    local pageWidth = math.min(112, available * 112 / 654)
    local categoryX = NAV_LEFT + pageWidth + 17
    local categoryWidth = math.max(1, width - NAV_RIGHT - categoryX)
    local rows = GetFeatureRows()
    local blockHeight = GetBlockHeight(rows)
    local layout = { buttons = {}, height = blockHeight + NAV_TOP * 2,
        dividerX = NAV_LEFT + pageWidth + 8, blockHeight = blockHeight, rows = rows }
    local features, management, columns = {}, {}, 1
    for index, tab in ipairs(BLU.OptionsTabs or {}) do
        if tab.feature and not tab.placeholder then
            columns = math.max(columns, tab.col)
        end
        if not tab.hidden and not tab.placeholder then
            if tab.section == "management" then
                management[#management + 1] = index
            elseif tab.feature then
                local row = features[tab.row] or {}
                row[tab.col] = index
                features[tab.row] = row
            end
        end
    end
    local pageHeight = (blockHeight - 2 * math.max(0, #management - 1)) / math.max(1, #management)
    for row, index in ipairs(management) do
        layout.buttons[#layout.buttons + 1] = {
            index = index, x = NAV_LEFT, y = -NAV_TOP - (row - 1) * (pageHeight + 2),
            width = pageWidth, height = pageHeight, row = row, management = true,
        }
    end
    local rowHeight = (blockHeight - (rows - 1) * 5) / rows
    local tileWidth = math.max(1, (categoryWidth - (columns - 1) * 5) / columns)
    for row = 1, rows do
        local entries = features[row] or {}
        for col = 1, columns do
            local index = entries[col]
            if index then
                layout.buttons[#layout.buttons + 1] = {
                    index = index, x = categoryX + (col - 1) * (tileWidth + 5),
                    y = -NAV_TOP - (row - 1) * (rowHeight + 5),
                    width = tileWidth, height = rowHeight, row = row,
                }
            end
        end
    end
    return layout
end

function Tabs:GetContainerHeight()
    return GetBlockHeight(GetFeatureRows()) + NAV_TOP * 2
end

function Tabs:RefreshLayout()
    if not self.container or self.container:GetWidth() <= 0 then return end
    local layout = self:ComputeNavigationLayout(self.container:GetWidth())
    for _, entry in ipairs(layout.buttons) do
        local button = self.buttons and self.buttons[entry.index]
        if button then
            button.tabX, button.tabY = entry.x, entry.y
            button.tabWidth, button.tabHeight = entry.width, entry.height
            button.tabLayoutRow = entry.row
            button:UpdatePosition()
            -- Navigation remains available from every page, including the
            -- initial General page. Selection changes content, not discovery.
            button:Show()
        end
    end
    if self.divider then
        self.divider:ClearAllPoints()
        self.divider:SetPoint("TOPLEFT", self.container, "TOPLEFT", layout.dividerX, -NAV_TOP)
        self.divider:SetSize(1, layout.blockHeight)
        self.divider:SetColorTexture(BLU.Color("border", 43/255, 57/255, 75/255, 1))
        self.divider:Show()
    end
    self.layoutRows = layout.rows
    return self.layoutRows
end

BLU.CreateTabButton = function(parent, text, index, row, col, panel, icon)
    local isSounds = text == "Sounds"
    local button = CreateSquareButton(parent, text, function(self, mouseButton)
        if isSounds and mouseButton == "RightButton" then
            _G.RGXFramework:GetDropdowns():CreateContextMenu({
                parentFrame = self, anchor = "cursor",
                items = { { text = "Manage Sounds…", func = function()
                    panel:SelectTab(index)
                end } },
            })
        else
            panel:SelectTab(index)
        end
    end, isSounds and "Manage sound packs and custom sounds."
        or ("Open " .. text))
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.tabIndex, button.tabRow, button.tabCol = index, row, col
    button.isManagement = BLU.OptionsTabs[index].section == "management"
    button.text = button.label
    button.label:SetJustifyH("LEFT")
    if icon then
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetSize(16, 16)
        button.icon:SetPoint("LEFT", 6, 0)
        button.icon:SetTexture(icon)
        button.label:ClearAllPoints()
        button.label:SetPoint("LEFT", button.icon, "RIGHT", 4, 0)
        button.label:SetPoint("RIGHT", -5, 0)
    end
    function button:UpdatePosition()
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", parent, "TOPLEFT", self.tabX or NAV_LEFT, self.tabY or -NAV_TOP)
        self:SetSize(self.tabWidth or 112, self.tabHeight or 24)
    end
    button:HookScript("OnShow", function(self) self:UpdatePosition() end)
    button:UpdatePosition()
    return button
end

function Tabs:CreateCombatSegments(host, pager, labels, columns)
    -- Keep the framework pager and replace only its navigation presentation.
    pager.pillTabs:Hide()
    local bar = CreateFrame("Frame", nil, host, "BackdropTemplate")
    bar:SetAllPoints(host)
    bar:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    bar:SetBackdropBorderColor(BLU.Color("border", 43/255, 57/255, 75/255, 1))
    bar.buttons, bar.dividers = {}, {}
    columns = columns or #labels
    for index, text in ipairs(labels) do
        local button = CreateSquareButton(bar, text, function() pager:SetPage(index) end, "Open " .. text)
        button.segmented = true
        button.border:Hide()
        button.underline = button:CreateTexture(nil, "OVERLAY")
        button.underline:SetPoint("BOTTOMLEFT", 0, 0)
        button.underline:SetPoint("BOTTOMRIGHT", 0, 0)
        button.underline:SetHeight(2)
        bar.buttons[index] = button
        if (index - 1) % columns > 0 then
            local divider = bar:CreateTexture(nil, "OVERLAY")
            divider:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
            divider:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
            divider:SetWidth(1)
            divider:SetColorTexture(BLU.Color("border", 43/255, 57/255, 75/255, 1))
            bar.dividers[#bar.dividers + 1] = divider
        end
    end
    function bar:Refresh()
        local width = math.max(1, self:GetWidth() - 2) / columns
        local height = math.max(1, self:GetHeight() - 2) / math.ceil(#self.buttons / columns)
        for index, button in ipairs(self.buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self, "TOPLEFT", 1 + ((index - 1) % columns) * width,
                -1 - math.floor((index - 1) / columns) * height)
            button:SetSize(width, height)
            button:SetActive(index == pager:GetPage())
        end
    end
    bar:HookScript("OnSizeChanged", function() bar:Refresh() end)
    bar:HookScript("OnShow", function() bar:Refresh() end)
    bar:Refresh()
    return bar
end
