-- The General tab Channel Volume slider spans the Sound Output card. A
-- fixed-width track left a dead gap beside the value and reset button.
local function read(path)
    local file = assert(io.open(path, "rb"))
    local value = file:read("*a")
    file:close()
    return value
end

local source = read("core/interface/options/general.lua")
local function check(cond, msg) if not cond then error("CHECK FAILED: " .. msg, 2) end end

check(source:find('label = "Channel Volume"', 1, true), "the Channel Volume slider is present")
check(source:find("volumeSlider:ClearAllPoints()", 1, true),
    "the old fixed-width anchor is cleared")
check(source:find('volumeSlider:SetPoint("TOPLEFT", soundSection.content, "TOPLEFT", 8, -120)', 1, true),
    "the slider starts inside the card")
check(source:find('volumeSlider:SetPoint("TOPRIGHT", soundSection.content, "TOPRIGHT", -8, -120)', 1, true),
    "the slider track, value and reset button reach the card's right edge")
check(source:find('fullWidthTrack = true', 1, true),
    "the framework slider uses its full-width track layout")
check(not source:find('volumeSlider:SetPoint("TOPLEFT", 8, -120)', 1, true),
    "no parent-relative fixed anchor remains")

local panel = read("core/interface/options/sound_panel.lua")
check(panel:find('container:HookScript("OnSizeChanged", RefreshControlLayout)', 1, true),
    "late-sized faction sound rows reflow their selectors")
check(panel:find('container:HookScript("OnShow", RefreshControlLayout)', 1, true),
    "reopened sound rows refresh their current layout")
check(panel:find('container:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, yOffset)', 1, true),
    "sound cards align with the page header's right edge")
local sounds = read("core/interface/options/sounds.lua")
check(sounds:find('installedPanel:SetPoint("TOPRIGHT", content, "TOP", -4, -56)', 1, true)
    and sounds:find('managerPanel:SetPoint("TOPLEFT", pageContent, "TOP", 4, -56)', 1, true),
    "Sounds uses the same eight-pixel two-column gutter as General")
local design = read("core/interface/design.lua")
check(design:find('function Design:CreateOptionsScrollPage(parent, height)', 1, true)
    and design:find('scroll:SetAllPoints(parent)', 1, true),
    "scrolling content does not add another outer page inset")
check(panel:find('BLU.Modules.design:GetSoundSelectorWidth(availableWidth)', 1, true),
    "sound selector widths do not change when a selection hides volume")
local combat = read("core/interface/options/combat.lua")
check(combat:find('BLU.Modules.design:GetSoundSelectorWidth(width)', 1, true),
    "combat and event selectors share the same width calculation")
check(combat:find('dropdownLabel:SetMaxLines(1)', 1, true)
    and panel:find('dropdownButtonLabel:SetMaxLines(1)', 1, true),
    "selected sound names cannot wrap inside a fixed-height selector")
local debug = read("modules/Debug/Debug.lua")
check(debug:find('BLU.CreatePageHeader(content, {', 1, true)
    and debug:find('title = "Debug Scopes"', 1, true),
    "Debug uses the common page header and approved titled scope card")
check(debug:find('centerColumns = true', 1, true)
    and debug:find('rowStep = 40', 1, true),
    "Debug retains the approved centered compact scope grid")
check(debug:find('toggle:SetAllPoints(switchFrame)', 1, true),
    "the whole Debug switch track is clickable, not just the sliding knob")
check(debug:find('BLU:Print("Debug mode enabled', 1, true),
    "enabling Debug Mode confirms in chat instead of looking inert")
local classicTabs = read("core/interface/options/tabs-classic.lua")
check(classicTabs:find('CreateOptionsScrollPage(scrollHost', 1, true)
    and classicTabs:find('0, -32)', 1, true),
    "Classic long sound pages scroll without sliding under Close")
check(classicTabs:find('spacing.soundRowHeight + spacing.gap', 1, true),
    "Classic simple pages share the standard sound-row spacing")
check(classicTabs:find('row = 2, col = 3, feature = "honorrank"', 1, true)
    and classicTabs:find('row = 2, col = 4, feature = "hardcore"', 1, true)
    and classicTabs:find('row = 3, col = 1, feature = "loot"', 1, true)
    and classicTabs:find('row = 3, col = 2, feature = "collectibles"', 1, true)
    and not classicTabs:find('Reserved(', 1, true),
    "Classic common features use the approved four-column, one-home ordering")
local tabs = read("core/interface/options/tabs.lua")
check(tabs:find('function BLU.GetOptionIcon(key)', 1, true)
    and panel:find('icon = BLU.GetOptionIcon(eventType)', 1, true),
    "tabs and page headers use the same icon owner")
check(panel:find('loot = "loot",', 1, true)
    and not panel:find('RETAIL_EVENT_MODULE_MAP', 1, true),
    "Loot and Collections retain separate module ownership")
check(combat:find('design:WithStyle("materialround"', 1, true)
    and combat:find('pager.pillTabs.buttons', 1, true)
    and combat:find('pager.pillTabs:Refresh()', 1, true),
    "Combat subpages reuse the framework's rounded materialround pills")
check(tabs:find('levelup = "Interface\\\\AddOns\\\\BLU\\\\media\\\\Textures\\\\levelup.tga"', 1, true),
    "the Level Up icon is bundled and identical on every client")
local foreverTabs = read("core/interface/options/tabs-forever.lua")
check(tabs:find('TAB_MANAGEMENT_FIRST_COLUMN = 1', 1, true)
    and tabs:find('row = 1, col = 4, feature = "renownrank"', 1, true)
    and tabs:find('row = 4, col = 4, feature = "music"', 1, true)
    and foreverTabs:find('row = 1, col = 4, feature = "achievement"', 1, true)
    and foreverTabs:find('row = 3, col = 4, feature = "music"', 1, true)
    and not foreverTabs:find('Reserved', 1, true),
    "management starts at column one, Renown stays in its own Retail slot, and Music sits bottom-right")
check(tabs:find('icon = BLU.GetOptionIcon("levelup")', 1, true)
    and foreverTabs:find('icon = BLU.GetOptionIcon("levelup")', 1, true)
    and classicTabs:find('icon = BLU.GetOptionIcon("levelup")', 1, true),
    "Retail, Forever and Classic tab rows all use the shared Level Up icon")
check(tabs:find("if button.isManagement and D and D.IsThemeOverride", 1, true)
    and tabs:find("elseif not button.isManagement and D and D.WithStyle and D.ApplyPanel then", 1, true),
    "theme overrides cannot replace the approved feature-tab cut corners")
check(not combat:find("design:ApplyPanel(button", 1, true),
    "Combat pager chips are not skinned a second time")
check(combat:find("pager = _G.RGXFramework:GetUI():CreatePager(pagerHost, pagerOpts)", 1, true),
    "Combat pager chips are constructed once in the intended style")
check(source:find('soundDesc:SetPoint("TOPLEFT", 8, -8)', 1, true)
    and source:find('soundChannelLabel:SetPoint("TOPLEFT", 8, -52)', 1, true)
    and source:find('channelButton:SetPoint("TOPLEFT", soundSection.content, "TOPLEFT", 8, -72)', 1, true)
    and source:find('channelButton:SetPoint("TOPRIGHT", soundSection.content, "TOPRIGHT", -8, -72)', 1, true),
    "Sound Output description, selector and slider share the same card insets")

print("channel-volume-layout-test OK")
