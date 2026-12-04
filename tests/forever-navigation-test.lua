-- Forever owns the revised strip; the shared Retail/Classic implementation
-- and its existing geometry assertions remain unchanged.
local function check(value, message) assert(value, message) end
local function close(a, b) return math.abs(a - b) < 0.001 end
local function region(parent)
    local r = { parent = parent, width = 0, height = 0, shown = true, scripts = {} }
    function r:SetSize(w, h) self.width, self.height = w, h end
    function r:SetWidth(w) self.width = w end
    function r:SetHeight(h) self.height = h end
    function r:GetWidth() return self.width end
    function r:GetHeight() return self.height end
    function r:SetPoint(...) self.point = { ... } end
    function r:ClearAllPoints() self.point = nil end
    function r:SetAllPoints(p)
        p = p or self.parent
        self.width, self.height = p:GetWidth(), p:GetHeight()
    end
    function r:SetColorTexture(...) self.color = { ... } end
    function r:SetBackdropBorderColor(...) self.color = { ... } end
    function r:SetTextColor(...) self.color = { ... } end
    function r:SetText(text) self.value = text end
    function r:GetFont() return "game-font", 11, "" end
    function r:SetFont(...) self.font = { ... } end
    function r:SetWordWrap(wrap) self.wrap = wrap end
    function r:SetMaxLines(lines) self.lines = lines end
    function r:SetJustifyH(justify) self.justify = justify end
    function r:SetTexture(texture) self.texture = texture end
    function r:SetBackdrop(backdrop) self.backdrop = backdrop end
    function r:RegisterForClicks(...) self.clicks = { ... } end
    function r:SetShown(shown) self.shown = shown end
    function r:Hide() self.shown = false end
    function r:Show() self.shown = true end
    function r:HookScript(event, fn)
        self.scripts[event] = self.scripts[event] or {}
        table.insert(self.scripts[event], fn)
    end
    function r:Fire(event)
        for _, fn in ipairs(self.scripts[event] or {}) do fn(self) end
    end
    function r:CreateTexture() return region(self) end
    return r
end
local UI, design, dropdowns = {}, {}, {}
function design:WithStyle(style, fn)
    check(style == "framework", "Forever navigation explicitly requests square controls")
    return fn()
end
function UI:CreateButton(parent, opts)
    local button = region(parent)
    button.bg, button.border, button.label = region(button), region(button), region(button)
    button.label:SetText(opts.text)
    button.onClick, button.tooltipBody = opts.onClick, opts.tooltipBody
    return button
end
function dropdowns:CreateContextMenu(opts) self.lastMenu = opts end
_G.RGXFramework = {
    GetUI = function() return UI end,
    GetDesign = function() return design end,
    GetDropdowns = function() return dropdowns end,
}
_G.CreateFrame = function(_, _, parent) return region(parent) end
_G.BLU = {
    Modules = {}, PrintDebug = function() end,
    Color = function(_, ...) return ... end,
}
assert(loadfile("core/interface/options/tabs.lua"))("BLU")
assert(loadfile("core/interface/options/tabs-forever.lua"))("BLU")
local tabs = BLU.Modules.tabs
tabs:Init()
check(#BLU.OptionsTabs == 16, "four pages and twelve categories, no lost content or empty slots")
local byName = {}
for i, tab in ipairs(BLU.OptionsTabs) do
    byName[tab.text] = i
    check(not tab.placeholder, "no placeholder button")
end
for _, width in ipairs({ 600, 682, 900 }) do
    local layout = tabs:ComputeNavigationLayout(width)
    check(layout.height == 123 and layout.blockHeight == 103, "navigation retains the current container height")
    local groups = { {}, {}, {} }
    local pages = {}
    for _, entry in ipairs(layout.buttons) do
        if entry.management then
            pages[#pages + 1] = entry
        else
            groups[entry.row][#groups[entry.row] + 1] = entry
        end
    end
    local expected = {
        { "Level Up", "Quest", "Reputation", "Legacy" },
        { "Combat", "Bosses", "Honor", "Hardcore" },
        { "Loot", "Professions", "Collections", "Music" },
    }
    for row, entries in ipairs(groups) do
        check(#entries == 4, "uniform four-column rows")
        for col, entry in ipairs(entries) do
            check(entry.index == byName[expected[row][col]], "exact requested visual order")
            check(close(entry.width, entries[1].width), "equal widths within each row")
            check(entry.width > 60, "room for the live-font labels plus 16-unit icon")
            if col > 1 then
                check(close(entry.x - entries[col - 1].x - entries[col - 1].width, 5), "five-unit category gaps")
            end
        end
        local last = entries[#entries]
        check(close(last.x + last.width, width - 17), "every row stretches to the panel right edge")
        check(close(entries[1].x - layout.dividerX, 9), "eight units after the one-unit divider")
    end
    check(close(groups[1][1].width, groups[2][1].width), "every row uses the same width")
    check(close(groups[3][1].width, groups[1][1].width), "every button uses the old four-button-row width")
    for i, page in ipairs(pages) do
        check(page.x == 11, "management aligns with the sound panels")
        check(close(page.height, pages[1].height), "equal management heights")
        if i > 1 then
            check(close(pages[i - 1].y - pages[i - 1].height - page.y, 2), "two-unit management gaps")
        end
    end
    check(close(pages[4].y - pages[4].height, groups[3][1].y - groups[3][1].height), "shared bottom edge")
    check(pages[1].y == groups[1][1].y, "shared top edge")
end
local selected, sounds = tabs:ResolveSelection(byName.Sounds)
check(selected == byName["Level Up"] and sounds == byName.Sounds, "first Sounds visit opens first category")
tabs:ResolveSelection(byName.Combat)
tabs:ResolveSelection(byName.General)
check(not tabs.viewingSounds, "General hides categories")
selected = tabs:ResolveSelection(byName.Sounds)
check(selected == byName.Combat, "Sounds restores last category")
for _, name in ipairs({ "General", "Profiles", "Debug" }) do
    tabs:ResolveSelection(byName[name])
    check(not tabs.viewingSounds, name .. " hides the categories")
end
local managerIndex = tabs:ResolveSelection(byName.Sounds, true)
check(managerIndex == byName.Sounds and tabs.lastCategory == byName.Combat, "manager preserves last category")

local parent, panel = region(), {}
parent:SetSize(682, 123)
function panel:SelectTab(index, manager) self.index, self.manager = index, manager end
tabs.container, tabs.buttons = parent, {}
for i, spec in ipairs(BLU.OptionsTabs) do
    tabs.buttons[i] = BLU.CreateTabButton(parent, spec.text, i, spec.row, spec.col, panel, spec.icon)
end
local soundsButton = tabs.buttons[byName.Sounds]
soundsButton.onClick(soundsButton, "RightButton")
check(dropdowns.lastMenu.items[1].text == "Manage Sounds…", "management remains discoverable in Sounds context menu")
dropdowns.lastMenu.items[1].func()
check(panel.index == byName.Sounds and panel.manager, "context menu opens original sound management content")
soundsButton.onClick(soundsButton, "LeftButton")
check(panel.index == byName.Sounds and not panel.manager, "normal click uses last-category routing")
check(soundsButton.tooltipBody:find("Right-click", 1, true), "tooltip explains management access")
tabs:ResolveSelection(byName.General)
tabs:RefreshLayout()
local pageY = soundsButton.point[5]
check(tabs.buttons[byName.Combat].shown and soundsButton.shown,
    "every page and category stays visible while pages are selected")
tabs:ResolveSelection(byName.Sounds)
tabs:RefreshLayout()
check(tabs.buttons[byName.Combat].shown and soundsButton.point[5] == pageY, "page list never moves")
soundsButton:SetActive(true)
check(close(soundsButton.bg.color[1], 14/255) and close(soundsButton.bg.color[2], 58/255), "selected teal fill")
check(close(soundsButton.text.color[1], 103/255), "selected cyan text")
check(close(soundsButton.border.color[1], 34/255), "selected cyan border")
soundsButton:SetActive(false)
soundsButton:Fire("OnEnter")
check(close(soundsButton.border.color[1], 34/255), "hover lights the border")
soundsButton:Fire("OnLeave")
check(close(soundsButton.bg.color[1], 19/255) and close(soundsButton.border.color[1], 43/255), "leave restores exact unselected colors")

local pager = { page = 1, pillTabs = region() }
function pager:GetPage() return self.page end
function pager:SetPage(page) self.page = page if self.segments then self.segments:Refresh() end end
local host = region()
host:SetSize(654, 22)
local labels = { "Combat", "Offensive", "Defensive", "Crowd Control" }
local bar = tabs:CreateCombatSegments(host, pager, labels)
pager.segments = bar
check(not pager.pillTabs.shown, "Forever hides rounded pills without altering the framework pager")
check(#bar.buttons == 4 and #bar.dividers == 3, "connected bar has four segments and three dividers")
check(bar.backdrop.edgeSize == 1, "one square outer border")
for i, button in ipairs(bar.buttons) do
    check(close(button.width, (654 - 2) / 4), "segments fill the bar equally")
    check(not button.border.shown, "no separate segment outlines")
    check(button.label.value == labels[i], "current labels and order preserved")
    if i > 1 then
        local prev = bar.buttons[i - 1]
        check(close(button.point[4], prev.point[4] + prev.width), "no pill gaps")
    end
end
bar.buttons[4].onClick()
check(pager.page == 4 and bar.buttons[4].underline.shown and not bar.buttons[1].underline.shown,
    "click drives framework page and selected underline")
check(bar.buttons[4].underline.height == 2 and bar.buttons[1].bg.color[4] == 0,
    "two-unit selected underline; idle segments transparent")
BLU.Color = function(_, r, g, b, a) return r + 0.01, g, b, a end
bar:Refresh()
check(close(bar.buttons[4].bg.color[1], 14/255 + 0.01), "theme-token overrides still flow through BLU.Color")
check(BLU.OptionsTabs[byName.Bosses].icon == "Interface\\Icons\\INV_Misc_Head_Dragon_01"
    and BLU.OptionsTabs[byName.Music].icon == "Interface\\Icons\\INV_Misc_Note_05",
    "Bosses and Music use built-in game icons")
print("FOREVER NAVIGATION OK (uniform 4x3, routing, sound manager, square states, four Combat segments)")
