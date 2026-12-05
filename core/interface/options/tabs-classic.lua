--=====================================================================================
-- BLU - interface/options/tabs-classic.lua
-- Classic tab specification and its small Loot/Collections pages.
--=====================================================================================

local addonName = ...
local BLU = _G["BLU"]
local Tabs = BLU.Modules and BLU.Modules.tabs
if not Tabs or type(Tabs.Init) ~= "function" then
    BLU:PrintError("[Tabs/Classic] Shared tab system is unavailable")
    return
end

local function CreateSimpleSoundPage(panel, title, icon, module, description)
    local content = CreateFrame("Frame", nil, panel)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)
    local bg = content:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(BLU.Color("fill", 0.04, 0.06, 0.08, 0.35))
    local header = BLU.CreatePageHeader(content, {
        title = title, icon = icon, module = module, description = description,
    })
    return content, header
end

local function CreateSoundRows(scrollHost, rows)
    -- Keep the standard sound cards and scroll on smaller viewports.
    local spacing = BLU.Modules.design.OptionsLayout
    local stride = spacing.soundRowHeight + spacing.gap
    local canvas = BLU.Modules.design:CreateOptionsScrollPage(scrollHost, #rows * stride - spacing.gap)
    for index, row in ipairs(rows) do
        BLU.CreateSoundDropdown(canvas, row[1], row[2], -((index - 1) * stride), row[1])
    end
end

local function CreateClassicLootPanel(panel)
    local content = CreateSimpleSoundPage(panel, "Loot Sounds", BLU.GetOptionIcon("loot"),
        "loot", "Item quality and coin sounds")
    local pager = BLU.CreateSoundSubpages(content, { "Everyday Loot", "Epic & Legendary" })
    CreateSoundRows(pager.frames[1], {
        { "lootuncommon", "Uncommon Item Looted" },
        { "lootrare", "Rare Item Looted" },
        { "lootcoin", "Coin Looted" },
    })
    CreateSoundRows(pager.frames[2], {
        { "lootopepic", "Epic Item Looted" },
        { "lootlegendary", "Legendary Item Looted" },
    })
end

local function CreateClassicCollectionsPanel(panel)
    local content, header = CreateSimpleSoundPage(panel, "Collection Sounds", BLU.GetOptionIcon("collectibles"),
        "collectibles", "Mount and toy collection sounds")
    local scrollHost = CreateFrame("Frame", nil, content)
    scrollHost:SetPoint("TOPLEFT", header.bar, "BOTTOMLEFT", 0, -12)
    scrollHost:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", 0, -32)
    CreateSoundRows(scrollHost, {
        { "mount", "Mount Learned" },
        { "toy", "Toy Learned" },
    })
end

local baseInit = Tabs.Init
function Tabs:Init()
    baseInit(self)
    -- Mists adds Achievement and Battle Pets. Music availability is separate
    -- from those features; reduced Classic uses a full 5×2 grid with Music.
    local fullGrid = BLU.Catalog and BLU.Catalog.hasAchievements
    BLU.OptionsTabs = {
        -- Management
        {text = "General",      create = BLU.CreateGeneralPanel,   row = 1, col = 1, section = "management", icon = BLU.GetOptionIcon("general")},
        {text = "Profiles",     create = BLU.CreateProfilesPanel,  row = 1, col = 2, section = "management", icon = BLU.GetOptionIcon("profiles")},
        {text = "Sounds",       create = BLU.CreateSoundsPanel,    row = 1, col = 3, section = "management", icon = BLU.GetOptionIcon("sounds")},
        {text = "Debug",        create = BLU.CreateDebugPanel,     row = 1, col = 4, section = "management", icon = BLU.GetOptionIcon("debug")},
        {text = "Level Up", eventType = "levelup", row = fullGrid and 1 or 3, col = fullGrid and 1 or 2, feature = "levelup", icon = BLU.GetOptionIcon("levelup")},
        {text = "Quest",        eventType = "quest",               row = 1, col = 2, feature = "quest", icon = BLU.GetOptionIcon("quest")},
        {text = "Reputation", eventType = "reputation", row = fullGrid and 1 or 3, col = fullGrid and 3 or 1, feature = "reputation", icon = BLU.GetOptionIcon("reputation")},
        {text = "Combat", create = BLU.CreateCombatPanel, row = 2, col = 1, feature = "combat", icon = BLU.GetOptionIcon("combat")},
        {text = "Bosses", create = BLU.CreateCombatPagePanel, pageKind = "encounters", row = 2, col = 2, feature = "encounter", icon = BLU.GetOptionIcon("encounter")},
        {text = "Honor", eventType = "honorrank", row = 2, col = 3, feature = "honorrank", icon = BLU.GetOptionIcon("honorrank")},
        {text = "Hardcore", create = BLU.CreateHardcorePanel, row = fullGrid and 2 or 1, col = fullGrid and 4 or 3, feature = "hardcore", icon = BLU.GetOptionIcon("hardcore")},
        {text = "Loot", create = CreateClassicLootPanel, row = fullGrid and 3 or 1, col = 1, feature = "loot", icon = BLU.GetOptionIcon("loot")},
        {text = "Collections", create = CreateClassicCollectionsPanel, row = 3, col = fullGrid and 2 or 3, feature = "collectibles", icon = BLU.GetOptionIcon("collectibles")},
    }

    -- Fill the progression and collection rows only where those options exist.
    if fullGrid then
        BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
            text = "Achievement", eventType = "achievement", row = 1, col = 4,
            feature = "achievement", icon = BLU.GetOptionIcon("achievement"),
        }
    end
    if BLU.Catalog and BLU.Catalog.hasBattlePets then
        BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
            text = "Battle Pets", eventType = "battlepet", row = 3, col = 3,
            feature = "battlepet", icon = BLU.GetOptionIcon("battlepet"),
        }
    end
    for _, page in ipairs(BLU.Catalog and BLU.Catalog.combatPageTabs or {}) do
        if page == "Music" then
            if not fullGrid then
                for _, tab in ipairs(BLU.OptionsTabs) do
                    if tab.feature then
                        local slot = (tab.row - 1) * 3 + tab.col - 1
                        tab.row, tab.col = math.floor(slot / 5) + 1, slot % 5 + 1
                    end
                end
            end
            BLU.OptionsTabs[#BLU.OptionsTabs + 1] = {
                text = "Music", create = BLU.CreateCombatPagePanel, pageKind = "music",
                row = fullGrid and 3 or 2, col = fullGrid and 4 or 5,
                feature = "music", icon = BLU.GetOptionIcon("music"),
            }
            break
        end
    end
    BLU:PrintDebug("[Tabs/Classic] Registered " .. #BLU.OptionsTabs .. " tabs")
end
